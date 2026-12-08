import 'package:flutter/widgets.dart';

/// A [ScrollNotification] emitted when a turn scroll view updates position.
///
/// Listen with `NotificationListener<TurnScrollNotification>` for pagination
/// or scroll analytics without dealing with negative `minScrollExtent` values
/// from centered viewports.
class TurnScrollNotification extends ScrollNotification {
  /// Creates a turn scroll notification.
  TurnScrollNotification({
    required super.metrics,
    required super.context,
    required this.leadingExtent,
    required this.trailingExtent,
    required this.isProgrammatic,
    required this.isPinActive,
  });

  /// Logical pixels of content before the viewport (`>= 0`), matching
  /// `metrics.extentBefore` even when `minScrollExtent` is negative.
  final double leadingExtent;

  /// Logical pixels of content after the viewport (`>= 0`), matching
  /// `metrics.extentAfter`.
  final double trailingExtent;

  /// Whether this update came from programmatic scrolling (`scrollTo`,
  /// `scrollToBottom`, pinning, or initial positioning) rather than a user.
  final bool isProgrammatic;

  /// Whether the view's `pinnedId` currently controls auto-pinning.
  final bool isPinActive;

  @override
  void debugFillDescription(List<String> description) {
    super.debugFillDescription(description);
    description
      ..add('leadingExtent: ${leadingExtent.toStringAsFixed(1)}')
      ..add('trailingExtent: ${trailingExtent.toStringAsFixed(1)}')
      ..add('isProgrammatic: $isProgrammatic')
      ..add('isPinActive: $isPinActive');
  }
}
