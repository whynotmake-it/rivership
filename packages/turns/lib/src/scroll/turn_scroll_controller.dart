import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:motor/motor.dart';

/// A [Future] returned by [TurnScrollController.scrollTo] and
/// [TurnScrollController.scrollToBottom].
///
/// Completes with `true` when the scroll arrives cleanly and the motion
/// settles, or `false` if interrupted or cancelled. Because springs keep
/// settling after they visually finish, await [ended] to run follow-up work
/// (like highlighting a message) as soon as the motion looks done:
///
/// ```dart
/// final flight = controller.scrollTo(messageId);
/// if (await flight.ended) highlight(messageId);
/// ```
class TurnScrollFuture implements Future<bool> {
  /// Creates a scroll future from a settled future and an [ended] future.
  TurnScrollFuture(this._settled, {required this.ended});

  /// Creates an already-completed scroll future with [arrived].
  TurnScrollFuture.value({required bool arrived})
    : _settled = Future.value(arrived),
      ended = Future.value(arrived);

  final Future<bool> _settled;

  /// Completes when the scroll's perceived duration has passed.
  ///
  /// Resolves to `true` at the flight's [MotionFuture.ended] even while a
  /// spring is still settling, or `false` if interrupted or superseded. Jumps
  /// and instant motions complete on landing; retargeted flights complete
  /// with their final motion.
  final Future<bool> ended;

  @override
  Stream<bool> asStream() => _settled.asStream();

  @override
  Future<bool> catchError(
    Function onError, {
    bool Function(Object error)? test,
  }) => _settled.catchError(onError, test: test);

  @override
  Future<R> then<R>(
    // Future's own signature.
    // ignore: avoid_positional_boolean_parameters
    FutureOr<R> Function(bool value) onValue, {
    Function? onError,
  }) => _settled.then(onValue, onError: onError);

  @override
  Future<bool> timeout(
    Duration timeLimit, {
    FutureOr<bool> Function()? onTimeout,
  }) => _settled.timeout(timeLimit, onTimeout: onTimeout);

  @override
  Future<bool> whenComplete(FutureOr<void> Function() action) =>
      _settled.whenComplete(action);
}

/// Delegate connecting [TurnScrollController] to its attached scroll view.
///
/// Implemented by the turn scroll views; not for use outside this package.
@internal
abstract interface class TurnScrollDelegate {
  /// Scrolls to where the bottom was when called.
  ///
  /// When [motion] is non-null, it overrides the scroll view's
  /// `autoScrollMotion` for this flight (while still respecting reduced motion
  /// via `MediaQuery.disableAnimationsOf`).
  ///
  /// Returns `true` if the scroll arrived cleanly at the bottom, or `false` if
  /// interrupted by a user gesture, superseded by another programmatic scroll,
  /// or unable to scroll (e.g. empty list or detached position), once the
  /// motion has settled. [TurnScrollController] derives
  /// [TurnScrollFuture.ended] from the flight the view starts.
  Future<bool> scrollToBottom({required bool animate, Motion? motion});

  /// Scrolls to the item identified by [itemId].
  ///
  /// When [motion] is non-null, it overrides the scroll view's
  /// `autoScrollMotion` for this flight (while still respecting reduced motion
  /// via `MediaQuery.disableAnimationsOf`).
  ///
  /// Returns `true` if the scroll arrived cleanly on [itemId], or `false` if
  /// interrupted by a user gesture, superseded by another programmatic scroll,
  /// or [itemId] was not found, once the motion has settled.
  /// [TurnScrollController] derives [TurnScrollFuture.ended] from the flight
  /// the view starts.
  Future<bool> scrollTo(
    Object itemId, {
    required double alignment,
    required bool animate,
    Motion? motion,
  });

  /// Holds the item identified by [itemId] where it is on screen (see
  /// [TurnScrollController.hold]).
  void hold(Object itemId);

  /// Called immediately whenever the user initiates any scroll gesture
  /// (touch drag, mouse wheel, trackpad, scrollbar, or keyboard).
  void onUserScroll();

  /// The change in scroll origin to apply before the viewport lays out its
  /// slivers. Consumed once even if layout needs another pass.
  double takePendingCenterShift();

  /// What the lists hold where it is on screen as they lay out, given how
  /// far the view was from the bottom before this layout, [fromBottom].
  /// `null` when nothing on screen is held.
  TurnHold? readingHold({required double? fromBottom});

  /// The maximum scroll extent with the content's end at the bottom of the
  /// viewport, given the one the viewport computed, [maxScrollExtent].
  ///
  /// A viewport with a center never reports a maximum below `0` (the center
  /// at the top), so with less than a viewport of content from the center
  /// down, the end of the content could not reach the bottom.
  double resolveMaxScrollExtent({
    required double minScrollExtent,
    required double maxScrollExtent,
    required double viewportDimension,
  });

  /// Called synchronously during [ScrollPosition.applyContentDimensions] so
  /// initial positioning, reading holds, and keyboard-inset anchoring can
  /// adjust pixels without a 1-frame flash.
  ///
  /// The position still has its old limits: use the supplied range.
  /// [previousMaxScrollExtent] is the old maximum expressed in the same
  /// coordinates as [pixels], or `null` for the first layout.
  double? adjustPixelsOnDimensions({
    required double pixels,
    required double minScrollExtent,
    required double maxScrollExtent,
    required double viewportDimension,
    double? previousMaxScrollExtent,
  });

  /// Called when the position comes to rest (no drag, fling or flight is
  /// running).
  void onScrollIdle();

  /// Called whenever scroll metrics or pixels change so `isAwayFromBottom` and
  /// `distanceFromBottom` stay current.
  void onMetricsChanged(double pixels, double maxScrollExtent);

  /// Works out [TurnScrollController.visibleItems] after the next frame.
  void updateVisibleItems();
}

/// The first and last item IDs visible in the usable viewport.
///
/// Counts items at least partly visible between the top and bottom clearances
/// (such as an app bar, composer, or keyboard), ordered top to bottom.
@immutable
class TurnVisibleItems {
  /// Creates a visible range from [first] to [last].
  const TurnVisibleItems({required this.first, required this.last});

  /// The ID of the topmost visible item.
  final Object first;

  /// The ID of the bottommost visible item (newest seen in a chat).
  final Object last;

  @override
  bool operator ==(Object other) =>
      other is TurnVisibleItems && other.first == first && other.last == last;

  @override
  int get hashCode => Object.hash(first, last);

  @override
  String toString() => 'TurnVisibleItems($first..$last)';
}

/// A [ValueNotifier] that says whether anyone listens, and asks for a value
/// when the first listener arrives.
class _ListenedNotifier<T> extends ValueNotifier<T> {
  _ListenedNotifier(super.value, {required this.onListened});

  final VoidCallback onListened;

  bool get listened => hasListeners;

  @override
  void addListener(VoidCallback listener) {
    final first = !hasListeners;
    super.addListener(listener);
    if (first) onListened();
  }
}

/// Controls a `TurnScrollView` or `CustomTurnScrollView`.
///
/// Extends [ScrollController], so you can pass it to scrollbars and standard
/// Flutter scroll wrappers as well.
class TurnScrollController extends ScrollController {
  /// Creates a turn scroll controller.
  TurnScrollController({
    super.initialScrollOffset,
    super.keepScrollOffset,
    super.debugLabel,
  });

  final _isAwayFromBottom = ValueNotifier<bool>(false);
  final _distanceFromBottom = ValueNotifier<double>(0);
  final _isPinActive = ValueNotifier<bool>(false);
  final _isAutoScrolling = ValueNotifier<bool>(false);
  late final _visibleItems = _ListenedNotifier<TurnVisibleItems?>(
    null,
    onListened: () => _delegate?.updateVisibleItems(),
  );
  TurnScrollDelegate? _delegate;
  var _disposed = false;
  var _notifyScheduled = false;
  double _pendingDistanceBottom = 0;
  double _pendingThreshold = 160;
  bool _pendingPinActive = false;
  bool _pendingAutoScrolling = false;

  /// Whether the viewport is more than `jumpThreshold` above the bottom.
  ///
  /// Always reflects the true distance, including during auto-scrolls. Combine
  /// with [isAutoScrolling] to hide scroll-to-bottom buttons while a flight
  /// is in progress.
  ValueListenable<bool> get isAwayFromBottom => _isAwayFromBottom;

  /// Logical pixels between the current scroll offset and `maxScrollExtent`.
  ValueListenable<double> get distanceFromBottom => _distanceFromBottom;

  /// Whether the view's `pinnedId` currently owns auto-pinning.
  ///
  /// Clears immediately on any user scroll or when `pinnedId` is cleared.
  ValueListenable<bool> get isPinActive => _isPinActive;

  /// Whether a programmatic scroll flight is currently running.
  ///
  /// True during [scrollTo], [scrollToBottom], active `pinnedId` pinning, and
  /// initial positioning. Clears immediately on arrival or any user scroll.
  ValueListenable<bool> get isAutoScrolling => _isAutoScrolling;

  /// The first and last item IDs visible in the usable viewport, or `null`
  /// before layout.
  ///
  /// Useful for read receipts. Updated after frames that scroll or change
  /// content, and computed only while at least one listener is attached.
  ValueListenable<TurnVisibleItems?> get visibleItems => _visibleItems;

  /// Whether anything listens to [visibleItems]. Internal to turn scroll
  /// views.
  @internal
  bool get wantsVisibleItems => _visibleItems.listened;

  /// Updates [visibleItems]. Internal to turn scroll views.
  @internal
  void updateVisibleItems(TurnVisibleItems? items) {
    if (!_disposed) _visibleItems.value = items;
  }

  /// Attaches the owning view's delegate. Internal to turn scroll views.
  @internal
  void attachDelegate(TurnScrollDelegate delegate) {
    _delegate = delegate;
    for (final position in positions) {
      if (position is TurnScrollPosition) {
        position.delegate = delegate;
      }
    }
  }

  /// Detaches the owning view's delegate. Internal to turn scroll views.
  @internal
  void detachDelegate(TurnScrollDelegate delegate) {
    if (!identical(_delegate, delegate)) return;
    _delegate = null;
    for (final position in positions) {
      if (position is TurnScrollPosition) {
        position.delegate = null;
      }
    }
  }

  /// Updates the observable bottom-distance notifiers. Internal to turn scroll
  /// views.
  @internal
  void updateBottomDistance(double distance, {required double threshold}) {
    if (_disposed) return;
    _pendingDistanceBottom = math.max(0, distance);
    _pendingThreshold = threshold;
    _scheduleOrApplyNotifiers();
  }

  /// Updates [isPinActive]. Internal to turn scroll views.
  @internal
  void updatePinActive({required bool active}) {
    if (_disposed) return;
    _pendingPinActive = active;
    _scheduleOrApplyNotifiers();
  }

  /// Updates [isAutoScrolling]. Internal to turn scroll views.
  @internal
  void updateAutoScrolling({required bool active}) {
    if (_disposed) return;
    _pendingAutoScrolling = active;
    _scheduleOrApplyNotifiers();
  }

  void _scheduleOrApplyNotifiers() {
    if (SchedulerBinding.instance.schedulerPhase ==
        SchedulerPhase.persistentCallbacks) {
      if (_notifyScheduled) return;
      _notifyScheduled = true;
      SchedulerBinding.instance.addPostFrameCallback((_) {
        _notifyScheduled = false;
        if (!_disposed) _applyNotifiers();
      });
      return;
    }
    _applyNotifiers();
  }

  void _applyNotifiers() {
    if ((_distanceFromBottom.value - _pendingDistanceBottom).abs() > 0.5) {
      _distanceFromBottom.value = _pendingDistanceBottom;
    }
    final away = _pendingDistanceBottom > _pendingThreshold;
    // Update isAutoScrolling before isAwayFromBottom when entering an auto
    // scroll, and after isAwayFromBottom when leaving one, so listeners on
    // Listenable.merge([isAwayFromBottom, isAutoScrolling]) never observe a
    // transient (away: true, autoScrolling: false) intermediate state.
    if (_pendingAutoScrolling && !_isAutoScrolling.value) {
      _isAutoScrolling.value = true;
    }
    if (_isAwayFromBottom.value != away) {
      _isAwayFromBottom.value = away;
    }
    if (!_pendingAutoScrolling && _isAutoScrolling.value) {
      _isAutoScrolling.value = false;
    }
    if (_isPinActive.value != _pendingPinActive) {
      _isPinActive.value = _pendingPinActive;
    }
  }

  /// Scrolls to the bottom of the list.
  ///
  /// By default, freezes the target once the last item lays out so streaming
  /// tokens do not cause jitter. If `followBottom` is enabled on the view,
  /// the flight tracks growing content and keeps following after landing.
  ///
  /// Set [animate] to `false` to jump immediately, or pass [motion] to
  /// override the view's `autoScrollMotion`. Always jumps when
  /// `MediaQuery.disableAnimationsOf(context)` is `true`.
  ///
  /// The returned [TurnScrollFuture] resolves to `true` once settled at the
  /// bottom, or `false` if interrupted, superseded, empty, or unattached.
  /// Await [TurnScrollFuture.ended] to react as soon as the motion looks
  /// finished rather than waiting for the spring to settle.
  TurnScrollFuture scrollToBottom({bool animate = true, Motion? motion}) =>
      _fly(() => _delegate?.scrollToBottom(animate: animate, motion: motion));

  /// Scrolls to the item with [itemId], even if it is currently offscreen.
  ///
  /// [alignment] places the item within the usable viewport (below top
  /// padding, safe area, and sticky headers): `0.0` aligns its top, `0.5`
  /// centers it, and `1.0` aligns its bottom. Items taller than the usable
  /// viewport always show their top.
  ///
  /// Set [animate] to `false` to jump immediately, or pass [motion] to
  /// override `autoScrollMotion`. Always jumps when
  /// `MediaQuery.disableAnimationsOf(context)` is `true`.
  ///
  /// Resolves to `true` once settled on [itemId], or `false` if interrupted,
  /// superseded, or not found. Await [TurnScrollFuture.ended] to follow up as
  /// soon as the scroll looks finished:
  ///
  /// ```dart
  /// final flight = controller.scrollTo(messageId, alignment: 0.25);
  /// if (await flight.ended) highlight(messageId);
  /// ```
  TurnScrollFuture scrollTo(
    Object itemId, {
    double alignment = 0,
    bool animate = true,
    Motion? motion,
  }) => _fly(
    () => _delegate?.scrollTo(
      itemId,
      alignment: alignment,
      animate: animate,
      motion: motion,
    ),
  );

  /// Holds the item with [itemId] where it is on screen while content changes,
  /// until the next scroll.
  ///
  /// Call it as the user acts on an item that is about to change the layout,
  /// such as expanding or collapsing it, so what they tapped stays under
  /// their finger:
  ///
  /// ```dart
  /// onTap: () {
  ///   controller.hold(item.id);
  ///   setState(() => expanded = !expanded);
  /// }
  /// ```
  ///
  /// The item is held by its top: it grows and shrinks downward. It takes the
  /// place of the item at the view's `holdReadingAt` line, and like a user
  /// scroll it stops a running flight and lets go of `pinnedId` and
  /// `followBottom`. The view follows the bottom again once a scroll comes to
  /// rest there, or after [scrollToBottom].
  ///
  /// Any scroll, by the user or the app, ends the hold, as do
  /// [cancelAutoScroll] and the item leaving the screen. A fling or a bounce
  /// that is already running carries on. Near either end of the list the item
  /// can still move, when there is not enough content left to keep it in
  /// place.
  ///
  /// Does nothing when the item is not on screen, or not in a
  /// `TurnScrollView` or `SliverTurnList`.
  void hold(Object itemId) => _delegate?.hold(itemId);

  /// Runs one navigation and collects the `ended` of whichever motion the
  /// view starts for it (possibly frames later, after a recenter).
  TurnScrollFuture _fly(Future<bool>? Function() start) {
    final ended = Completer<bool>();
    for (final position in positions) {
      if (position is TurnScrollPosition) {
        position
          ..stopMomentum()
          ..endedSink = ended;
      }
    }
    final settled = start();
    if (settled == null) {
      ended.complete(false);
      return TurnScrollFuture.value(arrived: false);
    }
    final result = settled.then((arrived) {
      // Jumps, instant motions and early exits end when they land.
      if (!ended.isCompleted) ended.complete(arrived);
      for (final position in positions) {
        if (position is TurnScrollPosition &&
            identical(position.endedSink, ended)) {
          position.endedSink = null;
        }
      }
      return arrived;
    });
    return TurnScrollFuture(result, ended: ended.future);
  }

  /// Immediately cancels any active pin, [hold] or programmatic scroll flight.
  void cancelAutoScroll() {
    _delegate?.onUserScroll();
    for (final pos in positions) {
      if (pos is TurnScrollPosition) {
        pos.cancelTargetTracking();
      }
    }
  }

  @override
  void attach(ScrollPosition position) {
    super.attach(position);
    if (position is TurnScrollPosition) {
      position.delegate = _delegate;
    }
  }

  @override
  void detach(ScrollPosition position) {
    if (position is TurnScrollPosition &&
        identical(position.delegate, _delegate)) {
      position.delegate = null;
    }
    super.detach(position);
  }

  @override
  ScrollPosition createScrollPosition(
    ScrollPhysics physics,
    ScrollContext context,
    ScrollPosition? oldPosition,
  ) => TurnScrollPosition(
    physics: physics,
    context: context,
    initialPixels: initialScrollOffset,
    keepScrollOffset: keepScrollOffset,
    oldPosition: oldPosition,
    debugLabel: debugLabel,
    delegate: _delegate,
  );

  @override
  void dispose() {
    _disposed = true;
    for (final position in positions) {
      if (position is TurnScrollPosition &&
          identical(position.delegate, _delegate)) {
        position.delegate = null;
      }
    }
    _delegate = null;
    _isAwayFromBottom.dispose();
    _distanceFromBottom.dispose();
    _isPinActive.dispose();
    _isAutoScrolling.dispose();
    _visibleItems.dispose();
    super.dispose();
  }
}

/// A [ScrollPosition] backing [TurnScrollController].
///
/// Intercepts user scroll gestures (including mouse wheel and trackpad via
/// [pointerScroll]), applies pixel adjustments synchronously during
/// [applyContentDimensions], and drives [TargetTrackingScrollActivity].
class TurnScrollPosition extends ScrollPositionWithSingleContext {
  /// Creates a turn scroll position.
  TurnScrollPosition({
    required super.physics,
    required super.context,
    super.initialPixels,
    super.keepScrollOffset,
    super.oldPosition,
    super.debugLabel,
    this.delegate,
  });

  /// Owning view delegate.
  @internal
  TurnScrollDelegate? delegate;

  /// Receives the `ended` of the next flight this position starts, for the
  /// [TurnScrollFuture] of the navigation that is underway.
  @internal
  Completer<bool>? endedSink;

  var _applyingDimensions = false;
  double? _previousDistanceFromBottom;

  /// What the lists of this position's viewport hold where it is on screen
  /// in the layout underway.
  @internal
  TurnHold? get readingHold =>
      delegate?.readingHold(fromBottom: _previousDistanceFromBottom);
  var _programmaticMetrics = false;

  /// Whether a pending [ScrollMetricsNotification] belongs to a programmatic
  /// scroll update whose activity just finished.
  @internal
  bool get hasProgrammaticMetrics => _programmaticMetrics;

  /// Drives a live-target Motor spring toward the offset from [resolveTarget].
  ///
  /// Cancels on any user scroll and returns `true` if settled cleanly, or
  /// `false` if interrupted or unresolvable. If a [TurnScrollController]
  /// navigation is underway, completes its [TurnScrollFuture.ended] too.
  Future<bool> animateToTarget({
    required double? Function() resolveTarget,
    required Motion motion,
    TickerProvider? vsync,
  }) {
    if (!hasPixels || !hasContentDimensions) return Future.value(false);
    final initialTarget = resolveTarget();
    if (initialTarget == null) return Future.value(false);
    final clamped = initialTarget.clamp(minScrollExtent, maxScrollExtent);
    if ((pixels - clamped).abs() <= 0.5) {
      if (pixels != clamped) internalJumpTo(clamped);
      return Future.value(true);
    }
    final activity = TargetTrackingScrollActivity(
      this,
      initialPixels: pixels,
      initialTarget: clamped,
      resolveTarget: resolveTarget,
      motion: motion,
      vsync: vsync ?? context.vsync,
    );
    final sink = endedSink;
    if (sink != null) {
      endedSink = null;
      unawaited(
        activity.ended.then((value) {
          if (!sink.isCompleted) sink.complete(value);
        }),
      );
    }
    beginActivity(activity);
    activity.start();
    return activity.done;
  }

  /// Where [animateTo] is headed, in the pixels of the layout underway.
  double? _destination;

  /// Animates to [to], which keeps naming the same content when a layout
  /// corrects the offset on the way there.
  @override
  Future<void> animateTo(
    double to, {
    required Duration duration,
    required Curve curve,
  }) {
    // A scroll the app asks for is not the view's own: it lets go of a
    // bottom the view follows, as moveTo and jumpTo do.
    _onUserInterruption();
    _destination = to;
    return animateToTarget(
      resolveTarget: () => _destination,
      motion: CurvedMotion(duration, curve),
    );
  }

  /// Whether a [TargetTrackingScrollActivity] is active on this position.
  bool get isTrackingTarget => activity is TargetTrackingScrollActivity;

  /// Stops a fling that is still running, so a scroll the app asks for starts
  /// from where the content is, not from where the fling would take it.
  @internal
  void stopMomentum() {
    if (activity is BallisticScrollActivity) goIdle();
  }

  /// Stops any active [TargetTrackingScrollActivity] without moving pixels.
  void cancelTargetTracking() {
    if (isTrackingTarget) {
      goIdle();
    }
  }

  void _onUserInterruption() {
    _programmaticMetrics = false;
    delegate?.onUserScroll();
  }

  @override
  void beginActivity(ScrollActivity? newActivity) {
    final wasTracking = isTrackingTarget;
    // Disengage auto-pinning for any external or user-driven activity
    // (keyboard springs, scrollbar drags, fling ballistics, etc.).
    // Ignore activities started internally during applyContentDimensions (such
    // as BouncingScrollPhysics goBallistic while layout is converging).
    if (!_applyingDimensions &&
        newActivity != null &&
        newActivity is! IdleScrollActivity &&
        newActivity is! TargetTrackingScrollActivity) {
      _onUserInterruption();
    }
    super.beginActivity(newActivity);
    if (newActivity is IdleScrollActivity && _programmaticMetrics) {
      SchedulerBinding.instance.addPostFrameCallback((_) {
        scheduleMicrotask(() => _programmaticMetrics = false);
      });
    }
    if (!_applyingDimensions &&
        !_movingPixels &&
        newActivity is IdleScrollActivity &&
        hasPixels &&
        hasContentDimensions) {
      delegate?.onScrollIdle();
    }
    if (wasTracking != isTrackingTarget && hasPixels && hasContentDimensions) {
      delegate?.onMetricsChanged(pixels, maxScrollExtent);
    }
  }

  @override
  ScrollHoldController hold(VoidCallback holdCancelCallback) {
    _onUserInterruption();
    return super.hold(holdCancelCallback);
  }

  @override
  Drag drag(DragStartDetails details, VoidCallback dragCancelCallback) {
    _onUserInterruption();
    return super.drag(details, dragCancelCallback);
  }

  /// Stops a fling when fingers land on a trackpad, but lets the next
  /// swipe carry its momentum.
  ///
  /// The platform reports the touch as a scroll of zero, which on its own
  /// drops the fling's velocity, so a run of quick swipes keeps restarting
  /// from rest instead of speeding up as it does on a touch screen. The
  /// touch can also arrive after the next swipe has begun, where settling
  /// would cut that swipe off, so anything but a fling is left alone.
  void _catchFling() {
    final current = activity;
    if (current is IdleScrollActivity) {
      super.pointerScroll(0);
      return;
    }
    if (current is! BallisticScrollActivity) return;
    final caught = _CaughtFling(this, current.velocity);
    beginActivity(caught);
    // Fingers that rest without swiping settle the position as before.
    Timer(const Duration(milliseconds: 300), () {
      if (identical(activity, caught)) goBallistic(0);
    });
  }

  /// Whether [pointerScroll] or [jumpTo] is moving the position.
  ///
  /// Both go idle before they move the pixels, so coming to rest is only
  /// reported once it has moved: reported where it started, a wheel
  /// scrolling up from the bottom would re-arm following the bottom.
  var _movingPixels = false;

  void _movePixels(VoidCallback move) {
    final was = _movingPixels;
    _movingPixels = true;
    try {
      move();
    } finally {
      _movingPixels = was;
    }
  }

  @override
  void pointerScroll(double delta) {
    if (delta == 0) {
      _catchFling();
      return;
    }
    _onUserInterruption();
    _movePixels(() => super.pointerScroll(delta));
    if (!hasPixels || !hasContentDimensions) return;
    delegate?.onMetricsChanged(pixels, maxScrollExtent);
    if (activity is IdleScrollActivity) delegate?.onScrollIdle();
  }

  @override
  Future<void> moveTo(
    double to, {
    Duration? duration,
    Curve? curve,
    bool? clamp = true,
  }) {
    // External calls (Scrollable.ensureVisible, keyboard shortcuts, scrollbar
    // track taps) always disengage auto-pinning cleanly.
    _onUserInterruption();
    return super.moveTo(to, duration: duration, curve: curve, clamp: clamp);
  }

  @override
  bool applyViewportDimension(double viewportDimension) {
    // RenderViewport calls this once before its layout loop. Save the
    // distance before either the center or a sliver translates pixels.
    _previousDistanceFromBottom = hasContentDimensions && hasPixels
        ? maxScrollExtent - pixels
        : null;
    // A new center changes the meaning of pixels, not where the reader is.
    // Translate before laying out the lists, just like a sliver correction.
    // In particular, don't clamp away an overscroll or stop its simulation.
    final shift = delegate?.takePendingCenterShift() ?? 0;
    if (shift != 0) correctBy(shift);
    return super.applyViewportDimension(viewportDimension);
  }

  @override
  void correctBy(double correction) {
    super.correctBy(correction);
    if (_destination case final destination?) {
      _destination = destination + correction;
    }
    if (activity case final TargetTrackingScrollActivity tracking) {
      tracking.shiftBy(correction);
    }
  }

  @override
  bool applyContentDimensions(double minScrollExtent, double maxScrollExtent) {
    // The viewport's maximum, corrected so the content's end can always reach
    // the bottom (see TurnScrollDelegate.resolveMaxScrollExtent).
    final maxExtent = hasViewportDimension
        ? delegate?.resolveMaxScrollExtent(
                minScrollExtent: minScrollExtent,
                maxScrollExtent: maxScrollExtent,
                viewportDimension: viewportDimension,
              ) ??
              maxScrollExtent
        : maxScrollExtent;
    if (_applyingDimensions) {
      return super.applyContentDimensions(minScrollExtent, maxExtent);
    }
    _applyingDimensions = true;
    try {
      // Apply intentional positioning before Flutter adjusts the range and
      // informs the activity. correctBy also requests new dimensions when
      // the offset moved but the total extent didn't. This lets Flutter
      // resume a ballistic from the corrected pixels at its own velocity.
      var shifted = false;
      if (hasPixels && hasViewportDimension) {
        final adjusted = delegate?.adjustPixelsOnDimensions(
          pixels: pixels,
          minScrollExtent: minScrollExtent,
          maxScrollExtent: maxExtent,
          viewportDimension: viewportDimension,
          previousMaxScrollExtent: switch (_previousDistanceFromBottom) {
            final distance? => pixels + distance,
            null => null,
          },
        );
        if (adjusted != null) {
          final shift = adjusted.clamp(minScrollExtent, maxExtent) - pixels;
          if (shift.abs() > 0.5) {
            correctBy(shift);
            shifted = true;
          }
        }
      }
      final accepted = super.applyContentDimensions(minScrollExtent, maxExtent);
      delegate?.onMetricsChanged(pixels, maxExtent);
      return accepted && !shifted;
    } finally {
      _applyingDimensions = false;
    }
  }

  @override
  double setPixels(double newPixels) {
    if (newPixels != pixels) {
      _programmaticMetrics = isTrackingTarget || _internalJump;
    }
    final overscroll = super.setPixels(newPixels);
    if (hasPixels && hasContentDimensions) {
      delegate?.onMetricsChanged(pixels, maxScrollExtent);
    }
    return overscroll;
  }

  @override
  void didUpdateScrollMetrics() {
    try {
      super.didUpdateScrollMetrics();
    } finally {
      _programmaticMetrics = false;
    }
  }

  var _internalJump = false;

  /// A jump made by the scroll view itself (a teleport, a settling pass):
  /// unlike an app's [jumpTo], it does not release what the view holds on to.
  @internal
  void internalJumpTo(double value) {
    final wasInternal = _internalJump;
    _internalJump = true;
    try {
      jumpTo(value);
    } finally {
      _internalJump = wasInternal;
    }
  }

  @override
  void jumpTo(double value) {
    // A jump from the app is neither a user scroll nor ours: release the
    // anchor (a bottom to follow, a settled pin) like moveTo does.
    if (!_internalJump && !_applyingDimensions) _onUserInterruption();
    // Report the idle once the new offset is set.
    _movePixels(() => super.jumpTo(value));
    if (hasPixels && hasContentDimensions) {
      delegate
        ?..onScrollIdle()
        ..onMetricsChanged(pixels, maxScrollExtent);
    }
  }
}

/// What a list holds where it is on screen while what is before it changes
/// size, comes or goes, so the reader's place doesn't move.
///
/// The row at `line`, of those that start between `top` and `bottom` (all
/// from the top of the viewport): the one across it, or else the nearest.
/// One cut off by `top` may be the one that resizes, a photo loading as it
/// scrolls in, and held by its top it would push everything under it down:
/// it is held only when no row starts on screen. With an `item`, the row
/// that item is in instead.
///
/// The row is held by its top: what changes above it grows upward, what
/// changes below it, and the row itself, downward.
@internal
typedef TurnHold = ({
  double top,
  double bottom,
  double line,
  RenderObject? item,
});

/// A fling stopped by fingers landing on a trackpad.
///
/// It holds the position still but keeps the fling's velocity, so a swipe
/// that follows carries it on as the physics allow.
class _CaughtFling extends HoldScrollActivity {
  _CaughtFling(ScrollActivityDelegate delegate, this.velocity)
    : super(delegate: delegate);

  @override
  final double velocity;
}

/// A [ScrollActivity] driven by a Motor [SingleMotionController] that tracks
/// a live [resolveTarget] offset.
///
/// Retargets with preserved velocity as offscreen extents resolve, and
/// disposes on any user scroll.
class TargetTrackingScrollActivity extends ScrollActivity {
  /// Creates a target-tracking scroll activity.
  TargetTrackingScrollActivity(
    TurnScrollPosition super.delegate, {
    required double initialPixels,
    required double initialTarget,
    required this.resolveTarget,
    required Motion motion,
    required TickerProvider vsync,
  }) : _target = initialTarget,
       _position = delegate {
    _controller =
        SingleMotionController(
            motion: _resolveScrollMotion(motion, _position),
            vsync: vsync,
            initialValue: initialPixels,
          )
          ..addListener(_tick)
          ..addStatusListener(_onStatus);
  }

  static Motion _resolveScrollMotion(Motion motion, TurnScrollPosition pos) {
    if (motion is! SpringMotion) return motion;
    final scrollTolerance = pos.physics.toleranceFor(pos);
    final distance = math.max(
      motion.tolerance.distance,
      scrollTolerance.distance,
    );
    final velocity = math.max(
      motion.tolerance.velocity,
      scrollTolerance.velocity,
    );
    if (distance <= motion.tolerance.distance &&
        velocity <= motion.tolerance.velocity) {
      return motion;
    }
    return _ScrollSpringMotion(
      motion,
      tolerance: Tolerance(distance: distance, velocity: velocity),
    );
  }

  final TurnScrollPosition _position;

  /// Returns the current target scroll offset, queried on each tick.
  final double? Function() resolveTarget;

  late final SingleMotionController _controller;
  final _completer = Completer<bool>();
  final _ended = Completer<bool>();

  /// The motor future of the latest retarget; only its `ended` counts.
  MotionFuture? _flight;
  double _target;

  /// How far the position's pixels have shifted from the controller's.
  var _shift = 0.0;
  var _disposed = false;
  var _retargeting = false;

  /// Completes with `true` on clean arrival, or `false` if interrupted.
  Future<bool> get done => _completer.future;

  /// Completes with `true` when the latest motion's [MotionFuture.ended]
  /// fires, or `false` if interrupted first.
  Future<bool> get ended => _ended.future;

  @override
  bool get shouldIgnorePointer => false;

  @override
  bool get isScrolling => true;

  @override
  double get velocity => _disposed ? 0 : _controller.velocity;

  /// Starts the spring after [ScrollPosition.beginActivity] installs it.
  void start() {
    if (_disposed) return;
    _retarget(_target);
    // Synchronous motions (such as Motion.instant()) settle immediately without
    // firing a status transition if moving downward from `dismissed`.
    if (!_disposed && !_controller.isAnimating) {
      if (_position.hasContentDimensions) {
        final clamped = _inRange(_target);
        if ((clamped - _position.pixels).abs() > 0.01) {
          delegate.setPixels(clamped);
        }
      }
      _finish(arrived: true);
    }
  }

  /// Moves the flight by [delta] after a coordinate shift: where it is,
  /// where it is headed, and nothing about how it gets there.
  void shiftBy(double delta) {
    if (!_disposed) _shift += delta;
  }

  void _retarget(double nextTarget, {double? from, double? withVelocity}) {
    _target = nextTarget;
    _retargeting = true;
    try {
      final flight = _flight = _controller.animateTo(
        nextTarget,
        from: from,
        withVelocity: withVelocity,
      );
      unawaited(
        flight.ended.then((_) {
          if (identical(_flight, flight) && !_ended.isCompleted) {
            _ended.complete(true);
          }
        }),
      );
    } finally {
      _retargeting = false;
    }
  }

  void _tick() {
    if (_disposed || _retargeting || !_position.hasContentDimensions) return;
    final raw = resolveTarget();
    if (raw == null) {
      _finish(arrived: false);
      return;
    }
    final clamped = _inRange(raw);
    if ((clamped - _shift - _target).abs() > 0.5) {
      _retarget(clamped - _shift);
    }
    final next = _flownPixels();
    if (next != _position.pixels) {
      delegate.setPixels(next);
    }
  }

  void _onStatus(AnimationStatus status) {
    if (_disposed || _retargeting) return;
    // Directional SingleMotionController settles as `completed` when moving up
    // and `dismissed` when moving down — handle both settled states.
    if (!status.isAnimating) {
      var arrived = false;
      if (_position.hasContentDimensions) {
        // Apply the settled controller value before checking whether the live
        // target moved (Motor fires status listeners before value listeners on
        // completion, so a linear/curved motion's final step would otherwise
        // look > 1px short and spuriously restart).
        final settled = _flownPixels();
        if ((settled - _position.pixels).abs() > 0.01) {
          delegate.setPixels(settled);
        }
        final raw = resolveTarget();
        if (raw != null) {
          final clamped = _inRange(raw);
          if ((clamped - _position.pixels).abs() > 1) {
            _retarget(clamped - _shift, from: _position.pixels - _shift);
            if (!_disposed && _controller.isAnimating) return;
          }
          if ((clamped - _position.pixels).abs() > 0.01) {
            delegate.setPixels(clamped);
          }
          arrived = true;
        }
      }
      _finish(arrived: arrived);
    }
  }

  /// [pixels] within the scroll range.
  double _inRange(double pixels) =>
      pixels.clamp(_position.minScrollExtent, _position.maxScrollExtent);

  /// Where the flight has the position now. Past the scroll range only as
  /// far as the position already is, for a smooth pull-back from a bounce's
  /// overscroll, never pushing past it.
  double _flownPixels() => (_controller.value + _shift).clamp(
    math.min(_position.minScrollExtent, _position.pixels),
    math.max(_position.maxScrollExtent, _position.pixels),
  );

  void _finish({required bool arrived}) {
    if (_disposed) return;
    if (!_ended.isCompleted) _ended.complete(arrived);
    if (!_completer.isCompleted) _completer.complete(arrived);
    delegate.goIdle();
  }

  @override
  void dispose() {
    if (!_disposed) {
      _disposed = true;
      _controller
        ..removeListener(_tick)
        ..removeStatusListener(_onStatus)
        ..dispose();
      if (!_ended.isCompleted) _ended.complete(false);
      if (!_completer.isCompleted) _completer.complete(false);
    }
    super.dispose();
  }
}

/// Adapts a [SpringMotion] to scroll-pixel [tolerance] (from
/// [ScrollPhysics.toleranceFor]) so scroll springs settle once within one
/// physical pixel instead of ticking sub-millipixel tails for ~1s.
@immutable
class _ScrollSpringMotion extends Motion {
  const _ScrollSpringMotion(this.parent, {required super.tolerance});

  final SpringMotion parent;

  @override
  Duration? get duration => parent.duration;

  @override
  bool get needsSettle => parent.needsSettle;

  @override
  Simulation createSimulation({
    double start = 0,
    double end = 1,
    double velocity = 0,
  }) => SpringSimulation(
    parent.description,
    start,
    end,
    velocity,
    tolerance: tolerance,
    snapToEnd: parent.snapToEnd,
  );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is _ScrollSpringMotion &&
          parent == other.parent &&
          tolerance.distance == other.tolerance.distance &&
          tolerance.velocity == other.tolerance.velocity &&
          tolerance.time == other.tolerance.time;

  @override
  int get hashCode => Object.hash(
    parent,
    tolerance.distance,
    tolerance.velocity,
    tolerance.time,
  );
}
