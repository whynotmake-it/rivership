import 'package:flutter/widgets.dart';

/// One choice of a list of values: a select's option, a group's item.
///
/// Data, not a widget, so it lives in the foundation and every component
/// that offers choices uses the same shape.
@immutable
class CoilOption<T> {
  /// Creates a choice.
  const CoilOption({
    required this.value,
    required this.label,
    this.icon,
    this.searchText,
    this.semanticLabel,
    this.enabled = true,
  });

  /// What picking this choice reports.
  final T value;

  /// What the row shows, usually a [Text].
  ///
  /// The row styles it with [DefaultTextStyle] and [IconTheme], and screen
  /// readers read it.
  final Widget label;

  /// A leading glyph, sized and colored by the row through [IconTheme].
  final Widget? icon;

  /// The choice as plain text, for what needs a string: typeahead and
  /// filtering match it, and a select announces it as its value.
  ///
  /// When omitted, typeahead and filters use the visible text of a [Text]
  /// or [RichText] label. Provide this for custom widgets.
  final String? searchText;

  /// The text filters and editable comboboxes use. Custom labels without
  /// an explicit [searchText] don't participate in text matching.
  String? get effectiveSearchText => searchText ?? visibleLabelText(label);

  /// Names the choice for screen readers when [label] can't, such as an
  /// icon-only toggle.
  final String? semanticLabel;

  /// Whether the choice can be picked.
  ///
  /// Disabled rows are skipped by the highlight, the arrow keys, and
  /// typeahead.
  final bool enabled;
}

/// Visible text for typeahead, filtering and editable values. A spoken
/// abbreviation or accessibility hint must not replace what the user sees.
String? visibleLabelText(Widget label) => switch (label) {
  Text(:final data?) => data,
  Text(:final textSpan?) => textSpan.toPlainText(includeSemanticsLabels: false),
  RichText(:final text) => text.toPlainText(includeSemanticsLabels: false),
  _ => null,
};
