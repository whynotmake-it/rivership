import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// Layout state provided by [TurnSectionHeader] to section header widgets.
///
/// `TurnScrollView.sectioned` builds a header in one of three roles:
///
/// - **Inline**: scrolls in place inside the list.
/// - **Sticky** ([isSticky]): overlay pinned at the top for its section.
/// - **Stuck** ([isStuck]): inline header currently replaced by the sticky
///   overlay (see `TurnScrollView.stuckSectionHeaderBuilder`).
///
/// [slotOffset] and [pushOffset] change on every scroll frame. Read them in a
/// small `Builder` around what they animate; see
/// [TurnSectionHeader.slotOffsetOf].
@immutable
class TurnSectionHeaderData {
  /// Creates section header state.
  const TurnSectionHeaderData({
    this.isSticky = false,
    this.isStuck = false,
    this.slotOffset = 0,
    this.pushOffset = 0,
  });

  /// Whether this widget is the sticky overlay pinned at the top.
  final bool isSticky;

  /// Whether this inline header is currently represented by a sticky copy.
  ///
  /// Only built when `TurnScrollView.stuckSectionHeaderBuilder` is set;
  /// otherwise stuck inline headers are hidden.
  final bool isStuck;

  /// Distance in logical pixels from the sticky line to this section's inline
  /// header.
  ///
  /// Positive below the sticky line, `0` on it, and negative once scrolled
  /// past it. Both the inline header and its sticky copy report the same
  /// value, so they match at `0` during handover. Reports
  /// [double.negativeInfinity] on the sticky copy once the inline header is
  /// unmounted; clamp before mapping to visuals. Always `0` without sticky
  /// headers.
  final double slotOffset;

  /// Logical pixels the next header has pushed this sticky copy upward.
  ///
  /// `0` at rest, moving negative past minus the header's height as it slides
  /// out of view. Always `0` for inline headers.
  final double pushOffset;

  /// Returns a copy with the given fields replaced.
  TurnSectionHeaderData copyWith({
    bool? isSticky,
    bool? isStuck,
    double? slotOffset,
    double? pushOffset,
  }) => TurnSectionHeaderData(
    isSticky: isSticky ?? this.isSticky,
    isStuck: isStuck ?? this.isStuck,
    slotOffset: slotOffset ?? this.slotOffset,
    pushOffset: pushOffset ?? this.pushOffset,
  );

  @override
  bool operator ==(Object other) =>
      other is TurnSectionHeaderData &&
      other.isSticky == isSticky &&
      other.isStuck == isStuck &&
      other.slotOffset == slotOffset &&
      other.pushOffset == pushOffset;

  @override
  int get hashCode => Object.hash(isSticky, isStuck, slotOffset, pushOffset);

  @override
  String toString() =>
      'TurnSectionHeaderData(isSticky: $isSticky, isStuck: $isStuck, '
      'slotOffset: $slotOffset, pushOffset: $pushOffset)';
}

/// The aspects of [TurnSectionHeaderData] a widget can depend on.
enum _Aspect { isSticky, isStuck, slotOffset, pushOffset }

/// Exposes [TurnSectionHeaderData] to section headers via [BuildContext].
///
/// `TurnScrollView.sectioned` wraps every header it builds in this
/// [InheritedModel], so headers can adapt to their sticky state:
///
/// ```dart
/// sectionHeaderBuilder: (context, day) => DayPill(
///   day: day,
///   elevated: TurnSectionHeader.isStickyOf(context),
/// ),
/// ```
///
/// Like [MediaQuery], each field has a dedicated accessor so widgets rebuild
/// only when that field changes. Read [slotOffsetOf] and [pushOffsetOf] in a
/// small leaf widget since they update on every scroll frame.
///
/// Use the `maybe...Of` variants when reusing a header outside a scroll view;
/// they return `null` instead of throwing (like [MediaQuery.maybeSizeOf]):
///
/// ```dart
/// final elevated = TurnSectionHeader.maybeIsStickyOf(context) ?? false;
/// ```
///
/// You can also construct [TurnSectionHeader] directly in tests or previews.
// The aspect enum is private, as MediaQuery's is: the accessors are the API.
// ignore: library_private_types_in_public_api
class TurnSectionHeader extends InheritedModel<_Aspect> {
  /// Provides [data] to [child].
  const TurnSectionHeader({
    required this.data,
    required super.child,
    super.key,
  }) : _onOffsetsRead = null;

  /// A scope that tells the view when a widget reads a value that changes
  /// while scrolling, so the view only works those values out once read.
  const TurnSectionHeader._tracked({
    required this.data,
    required VoidCallback onOffsetsRead,
    required super.child,
  }) : _onOffsetsRead = onOffsetsRead;

  /// The data provided to the header below.
  final TurnSectionHeaderData data;

  final VoidCallback? _onOffsetsRead;

  static TurnSectionHeaderData? _maybeOf(
    BuildContext context, [
    _Aspect? aspect,
  ]) {
    final scope = InheritedModel.inheritFrom<TurnSectionHeader>(
      context,
      aspect: aspect,
    );
    // The offsets are read: all of the data, or one of the offsets.
    if (aspect == null ||
        aspect == _Aspect.slotOffset ||
        aspect == _Aspect.pushOffset) {
      scope?._onOffsetsRead?.call();
    }
    return scope?.data;
  }

  static TurnSectionHeaderData _of(BuildContext context, [_Aspect? aspect]) {
    final data = _maybeOf(context, aspect);
    assert(
      data != null,
      'No TurnSectionHeader above this widget: section header data is only '
      'available to widgets built by a TurnScrollView.sectioned section header '
      'builder.',
    );
    return data!;
  }

  /// Returns the full [TurnSectionHeaderData] for [context].
  ///
  /// Rebuilds on every scroll frame; prefer a single-field accessor.
  static TurnSectionHeaderData of(BuildContext context) => _of(context);

  /// Returns [TurnSectionHeaderData], or `null` outside a section header.
  ///
  /// Rebuilds on every scroll frame; prefer a `maybe...Of` field accessor.
  static TurnSectionHeaderData? maybeOf(BuildContext context) =>
      _maybeOf(context);

  /// Returns [TurnSectionHeaderData.isSticky] and rebuilds only on change.
  static bool isStickyOf(BuildContext context) =>
      _of(context, _Aspect.isSticky).isSticky;

  /// Returns [TurnSectionHeaderData.isStuck] and rebuilds only on change.
  static bool isStuckOf(BuildContext context) =>
      _of(context, _Aspect.isStuck).isStuck;

  /// Returns [TurnSectionHeaderData.slotOffset], rebuilding on scroll frames.
  static double slotOffsetOf(BuildContext context) =>
      _of(context, _Aspect.slotOffset).slotOffset;

  /// Returns [TurnSectionHeaderData.pushOffset], rebuilding during pushes.
  static double pushOffsetOf(BuildContext context) =>
      _of(context, _Aspect.pushOffset).pushOffset;

  /// Returns [isStickyOf], or `null` outside a section header.
  static bool? maybeIsStickyOf(BuildContext context) =>
      _maybeOf(context, _Aspect.isSticky)?.isSticky;

  /// Returns [isStuckOf], or `null` outside a section header.
  static bool? maybeIsStuckOf(BuildContext context) =>
      _maybeOf(context, _Aspect.isStuck)?.isStuck;

  /// Returns [slotOffsetOf], or `null` outside a section header.
  static double? maybeSlotOffsetOf(BuildContext context) =>
      _maybeOf(context, _Aspect.slotOffset)?.slotOffset;

  /// Returns [pushOffsetOf], or `null` outside a section header.
  static double? maybePushOffsetOf(BuildContext context) =>
      _maybeOf(context, _Aspect.pushOffset)?.pushOffset;

  @override
  bool updateShouldNotify(TurnSectionHeader oldWidget) =>
      data != oldWidget.data;

  @override
  bool updateShouldNotifyDependent(
    TurnSectionHeader oldWidget,
    // ignore: library_private_types_in_public_api
    Set<_Aspect> dependencies,
  ) {
    final old = oldWidget.data;
    return dependencies.any(
      (aspect) => switch (aspect) {
        _Aspect.isSticky => data.isSticky != old.isSticky,
        _Aspect.isStuck => data.isStuck != old.isStuck,
        _Aspect.slotOffset => data.slotOffset != old.slotOffset,
        _Aspect.pushOffset => data.pushOffset != old.pushOffset,
      },
    );
  }

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties.add(DiagnosticsProperty('data', data));
  }
}

/// Provides the latest value of [data] to [child] without rebuilding [child]
/// itself: only the widgets below that read a changed value rebuild.
@internal
class TurnSectionHeaderScope extends StatelessWidget {
  /// Provides [data] to [child].
  const TurnSectionHeaderScope({
    required this.data,
    required this.onOffsetsRead,
    required this.child,
    super.key,
  });

  /// The header's data, updated while scrolling.
  final ValueListenable<TurnSectionHeaderData> data;

  /// Called when a widget below reads [TurnSectionHeaderData.slotOffset] or
  /// [TurnSectionHeaderData.pushOffset] (or all of the data).
  final VoidCallback onOffsetsRead;

  /// The header.
  final Widget child;

  @override
  Widget build(BuildContext context) =>
      ValueListenableBuilder<TurnSectionHeaderData>(
        valueListenable: data,
        builder: (context, value, child) => TurnSectionHeader._tracked(
          data: value,
          onOffsetsRead: onOffsetsRead,
          child: child!,
        ),
        child: child,
      );
}
