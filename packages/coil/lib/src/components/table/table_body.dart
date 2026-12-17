import 'package:coil/foundation.dart';
import 'package:coil/primitives.dart';
import 'package:coil/src/components/table/table_column.dart';
import 'package:coil/src/components/table/table_row.dart';
import 'package:coil/src/components/table/table_style.dart';
import 'package:flutter/widgets.dart';
import 'package:motor/motor.dart';

/// The body: the rows over the table's highlight, selection and focus ring
/// layer.
///
/// The keyboard's focus ring sits on the [active] row while the keyboard drives
/// it, inset because the table clips.
class TableBody<T> extends StatelessWidget {
  /// Creates the body.
  const TableBody({
    required this.rows,
    required this.values,
    required this.columns,
    required this.widths,
    required this.metrics,
    required this.style,
    required this.labels,
    required this.active,
    required this.focusNode,
    required this.selection,
    required this.motion,
    required this.highlightMotion,
    required this.ringMotion,
    required this.rowMotions,
    required this.onActivate,
    required this.onToggle,
    super.key,
  });

  /// The rows' data, in order.
  final List<T> rows;

  /// The selected rows.
  final Set<T> values;

  /// The columns.
  final List<CoilTableColumn<T>> columns;

  /// The resolved column widths.
  final List<double> widths;

  /// The table's metrics.
  final CoilMetrics metrics;

  /// The table's resolved style.
  final CoilTableStyle style;

  /// Accessible names for the row actions.
  final CoilTableLabels labels;

  /// The active row.
  final CoilActiveItemController active;

  /// The table's focus node.
  final FocusNode focusNode;

  /// Paints the selected rows' blocks.
  final CoilSelectionBlocks selection;

  /// The table's motion tokens, for the ring's fades.
  final CoilMotion motion;

  /// The highlight's glide.
  final Motion highlightMotion;

  /// The ring's travel between rows.
  final Motion ringMotion;

  /// The rows' own motions.
  final TableRowMotions rowMotions;

  /// Opens a row, taking precedence over toggling on a tap.
  final ValueChanged<T>? onActivate;

  /// Toggles a row's selection.
  final ValueChanged<T>? onToggle;

  @override
  Widget build(BuildContext context) {
    final theme = CoilTheme.of(context);
    return CoilHoverRegion(
      activeItem: active,
      followFocus: false,
      child: ListenableBuilder(
        listenable: Listenable.merge([
          active,
          focusNode,
          CoilInputModality.instance,
        ]),
        builder: (context, _) {
          final focused = focusNode.hasPrimaryFocus && active.keyboardDriven
              ? active.index
              : null;
          final ring = CoilHighlight(
            debugLabel: 'CoilTable.ring',
            target: CoilInputModality.instance.value == CoilModality.keyboard
                ? focused
                : null,
            fadeIn: false,
            motion: ringMotion,
            exitMotion: motion.fadeExit,
            exitTravelMotion: ringMotion,
            fade: motion.fade,
            inflate: -style.ringInset!,
            decoration: ShapeDecoration(
              shape: RoundedSuperellipseBorder(
                borderRadius: BorderRadius.circular(
                  style.radius! - style.ringInset!,
                ),
                side: BorderSide(
                  color: theme.focusRing.colorOf(theme.colors),
                  width: theme.focusRing.width,
                ),
              ),
            ),
          );
          return CoilHoverHighlight(
            color: style.highlight,
            radius: style.radius,
            glideMotion: highlightMotion,
            background: [selection],
            foreground: [ring],
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final (i, row) in rows.indexed)
                  CoilHoverItem(
                    key: ValueKey<T>(row),
                    index: i,
                    child: TableBodyRow<T>(
                      index: i,
                      row: row,
                      columns: columns,
                      widths: widths,
                      focused: focused == i,
                      labels: labels,
                      selected: values.contains(row),
                      nextSelected:
                          i + 1 < rows.length && values.contains(rows[i + 1]),
                      last: i == rows.length - 1,
                      metrics: metrics,
                      style: style,
                      motions: rowMotions,
                      onActivate: onActivate,
                      onToggle: onToggle,
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}
