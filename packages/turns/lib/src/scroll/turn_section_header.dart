import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// Where a section header is and what it is doing, for the header to adapt
/// its look to: what [TurnSectionHeader] provides to the widgets that
/// `TurnScrollView.sectioned` builds for section headers.
///
/// A header can be built in three roles:
///
/// - **inline**, in the timeline, scrolling with it;
/// - **sticky** ([isSticky]), the copy held at the top while its section is
///   on screen;
/// - **stuck** ([isStuck]), an inline header the sticky copy stands in for
///   (see `TurnScrollView.stuckSectionHeaderBuilder`).
///
/// [slotOffset] and [pushOffset] change while scrolling. Read them where they
/// are used (a small `Builder` around a decoration, say) so only that part
/// rebuilds; see [TurnSectionHeader.slotOffsetOf].
@immutable
class TurnSectionHeaderData {
  /// Creates the data for a section header.
  const TurnSectionHeaderData({
    this.isSticky = false,
    this.isStuck = false,
    this.slotOffset = 0,
    this.pushOffset = 0,
  });

  /// Whether this is the sticky copy held at the top.
  final bool isSticky;

  /// Whether this is an inline header whose sticky copy is shown at the top in
  /// its place. Only built by `TurnScrollView.stuckSectionHeaderBuilder`;
  /// without one, a stuck header is hidden.
  final bool isStuck;

  /// Where the section's inline header is, relative to the sticky line (where
  /// the sticky copy rests), in logical pixels: positive below it, `0` on it,
  /// negative once it has scrolled past it (where it is stuck).
  ///
  /// The sticky copy reports the same value as the inline header of its
  /// section, so the two can share one look for each value and hand over
  /// seamlessly: at `0` both are in the same place. Once that inline header is
  /// no longer built (scrolled far past), the sticky copy reports
  /// [double.negativeInfinity]; clamp the value when mapping it to a look.
  ///
  /// Without sticky headers there is no sticky line and this is `0`.
  final double slotOffset;

  /// How far the next section's header has pushed the sticky copy up from the
  /// sticky line, in logical pixels: `0` at rest, down to minus the copy's
  /// height when it is pushed off the line, and beyond that while it slides
  /// out of view. Always `0` for an inline header.
  final double pushOffset;

  /// Creates a copy with the given fields replaced.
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

/// Provides [TurnSectionHeaderData] to a section header, like [MediaQuery]
/// does for the screen.
///
/// `TurnScrollView.sectioned` puts one above every header it builds, so a
/// section header builder reads where its header is and what it is doing from
/// its `context`:
///
/// ```dart
/// sectionHeaderBuilder: (context, day) => DayPill(
///   day: day,
///   elevated: TurnSectionHeader.isStickyOf(context),
/// ),
/// ```
///
/// Like [MediaQuery], each value has its own accessor, and a widget that reads
/// one rebuilds only when that value changes. [slotOffsetOf] and
/// [pushOffsetOf] change on every scroll frame: read them in a small widget
/// around what they drive, not at the top of the header.
///
/// The `…Of` accessors throw outside a section header. A header widget that
/// is also used elsewhere (a date pill in a search result, say) reads the
/// `maybe…Of` variants, which return `null` there and depend on the same one
/// value each, like [MediaQuery.maybeSizeOf]:
///
/// ```dart
/// final elevated = TurnSectionHeader.maybeIsStickyOf(context) ?? false;
/// ```
///
/// Build one yourself to show a header in a given role outside a scroll view,
/// in a test or a preview.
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

  /// All of the data; the widget rebuilds whenever any of it changes,
  /// including on every scroll frame. Prefer the accessor for the value you
  /// need.
  static TurnSectionHeaderData of(BuildContext context) => _of(context);

  /// All of the data, or `null` outside a section header; the widget rebuilds
  /// whenever any of it changes. Prefer the `maybe…Of` accessor for the value
  /// you need.
  static TurnSectionHeaderData? maybeOf(BuildContext context) =>
      _maybeOf(context);

  /// [TurnSectionHeaderData.isSticky]; rebuilds only when it changes.
  static bool isStickyOf(BuildContext context) =>
      _of(context, _Aspect.isSticky).isSticky;

  /// [TurnSectionHeaderData.isStuck]; rebuilds only when it changes.
  static bool isStuckOf(BuildContext context) =>
      _of(context, _Aspect.isStuck).isStuck;

  /// [TurnSectionHeaderData.slotOffset]; rebuilds when it changes, which is
  /// on every scroll frame.
  static double slotOffsetOf(BuildContext context) =>
      _of(context, _Aspect.slotOffset).slotOffset;

  /// [TurnSectionHeaderData.pushOffset]; rebuilds when it changes, which is
  /// on every frame of a push.
  static double pushOffsetOf(BuildContext context) =>
      _of(context, _Aspect.pushOffset).pushOffset;

  /// [isStickyOf], or `null` outside a section header.
  static bool? maybeIsStickyOf(BuildContext context) =>
      _maybeOf(context, _Aspect.isSticky)?.isSticky;

  /// [isStuckOf], or `null` outside a section header.
  static bool? maybeIsStuckOf(BuildContext context) =>
      _maybeOf(context, _Aspect.isStuck)?.isStuck;

  /// [slotOffsetOf], or `null` outside a section header.
  static double? maybeSlotOffsetOf(BuildContext context) =>
      _maybeOf(context, _Aspect.slotOffset)?.slotOffset;

  /// [pushOffsetOf], or `null` outside a section header.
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
