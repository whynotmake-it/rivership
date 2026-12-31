part of 'heroines.dart';

/// Controls the lifecycle of a heroine flight animation.
///
/// A flight has two animations running in parallel:
/// 1. **Route animation**: The page transition (managed by Navigator)
/// 2. **Spring animation**: The hero's position/size (managed by MotionControllers)
///
/// The controller is responsible for:
/// - Creating and managing the overlay entry showing the flying hero
/// - Coordinating the spring animations for position and size
/// - Handling flight diversions (when navigation direction changes mid-flight)
/// - Performing the "handoff" when the route animation completes
///
/// The flight ends only when both animations complete.
class _FlightController {
  _FlightController(this._spec, this.onEnd) {
    _spec.controllingHero._createMotionController(
      _spec,
      _onSpringAnimationStatusChanged,
    );
  }

  /// The current flight specification.
  _FlightSpec _spec;

  /// The current target location, updated on each frame when
  /// [_FlightSpec.shouldContinuouslyTrackTarget] is true.
  ///
  /// This allows the flight to smoothly redirect if the target widget moves
  /// during the animation (e.g., keyboard appears/disappears).
  HeroineLocation? _currentTargetLocation;

  /// Called when the flight ends (both animations complete), or is cut short
  /// because a heroine it needs was disposed.
  final VoidCallback onEnd;

  /// The overlay entry displaying the flying hero.
  OverlayEntry? overlayEntry;

  // ---------------------------------------------------------------------------
  // Animation Completion Tracking
  // ---------------------------------------------------------------------------

  /// Whether the spring animation has completed.
  bool _springAnimationComplete = false;

  /// Whether the route animation has completed.
  bool _routeAnimationComplete = false;

  /// Starts the flight animation.
  ///
  /// If [resetBoundingBox] is true, the controllers will restart from the
  /// current hero position/size instead of continuing from their previous
  /// animation state.
  /// This is useful when diverting a flight in certain cases, see
  /// [_FlightController.divert].
  void startFlight({bool resetBoundingBox = false}) {
    _attachTo(_spec);
    _spec.toHero._startFlight(_spec);

    // For user gesture transitions, we don't show the overlay yet
    // (the hero is still being dragged by the user)
    if (_spec.isUserGestureTransition) {
      return;
    }

    _spec.fromHero._startFlight(_spec);
    if (overlayEntry == null) {
      _spec.overlay.insert(
        overlayEntry = OverlayEntry(builder: _buildOverlay),
      );
    }

    // Get any velocity from a preceding gesture (e.g., drag-to-dismiss)
    final fromHeroVelocity = HeroineVelocity.of(_spec.fromHero.context);
    _spec.routeAnimation.addStatusListener(_onRouteAnimationStatusChanged);

    // Initialize the current target location
    _currentTargetLocation = _spec.toHeroLocation;

    // Set up continuous target tracking if enabled
    if (_spec.shouldContinuouslyTrackTarget) {
      _spec.controllingHero._motionController
          ?.addListener(_onMotionControllerUpdate);
    }

    // Animate position and size to the destination
    _spec.controllingHero._motionController
      ?..motion = _spec.motion
      ..animateTo(
        _spec.toHeroLocation,
        from: resetBoundingBox ? _spec.fromHeroLocation : null,
        withVelocity: switch (fromHeroVelocity) {
          final v? => HeroineLocation._velocity(v),
          null => null,
        },
      );
  }

  /// Called on every frame when continuous target tracking is enabled.
  ///
  /// Checks if the target widget has moved and redirects the animation
  /// to the new position if needed.
  void _onMotionControllerUpdate() {
    if (_routeAnimationComplete) return;

    final newTargetLocation = _FlightSpec._locationFor(
      _spec.toHero,
      _spec.toRoute.subtreeContext,
    );

    // Only redirect if the target has actually moved
    if (newTargetLocation != _currentTargetLocation &&
        newTargetLocation.isValid) {
      _currentTargetLocation = newTargetLocation;
      _spec.controllingHero._motionController?.animateTo(newTargetLocation);
    }
  }

  /// Diverts this flight to a new destination.
  ///
  /// This happens when navigation direction changes mid-flight
  /// (e.g., user swipes back during a push transition).
  void divert(_FlightSpec toSpec) {
    final fromSpec = _spec;
    _spec = toSpec;

    // Clean up continuous target tracking from the previous spec
    if (fromSpec.shouldContinuouslyTrackTarget) {
      fromSpec.controllingHero._motionController
          ?.removeListener(_onMotionControllerUpdate);
    }

    // Reset the tracked target location for the new flight
    _currentTargetLocation = null;

    _detachFrom(fromSpec);
    fromSpec.dispose();
    fromSpec.routeAnimation
        .removeStatusListener(_onRouteAnimationStatusChanged);

    _transferMotionControllers(
      from: fromSpec.controllingHero,
      to: toSpec.controllingHero,
    );

    // Reset completion flags for the new flight
    _springAnimationComplete = false;
    _routeAnimationComplete = false;

    final fromChanged = toSpec.fromHero == fromSpec.toHero &&
        toSpec.fromHeroLocation != fromSpec.toHeroLocation;

    /// If the position of the new source hero is different from when it was
    /// the toHero in the previous flight, we need to reset the bounding box
    /// of the motion controllers to avoid visual glitches.
    startFlight(
      resetBoundingBox: fromChanged,
    );

    // A flight that turns around keeps its shuttle, which plays backwards with
    // the route animation. A flight between other heroines needs a new one:
    // until the overlay entry rebuilds, it draws the previous flight's.
    final turnsAround = toSpec.fromHero == fromSpec.toHero &&
        toSpec.toHero == fromSpec.fromHero;
    if (!turnsAround) overlayEntry?.markNeedsBuild();
  }

  /// Transfers motion controller ownership between hero states.
  void _transferMotionControllers({
    required _HeroineState from,
    required _HeroineState to,
  }) {
    if (from == to) return;

    // The previous controlling hero may have been disposed while its flight
    // was still registered (e.g. a back gesture popped its route mid-spring),
    // which already disposed and cleared its controller. Start the diverted
    // flight on a fresh controller instead of transferring a missing one.
    final motionController = from._motionController;
    if (motionController == null) {
      to._createMotionController(_spec, _onSpringAnimationStatusChanged);
      return;
    }

    to._linkRedirectedMotionController(motionController);
    from._unlinkMotionControllers();
  }

  // ---------------------------------------------------------------------------
  // Flight Handoff
  // ---------------------------------------------------------------------------

  /// Hands off the flight to the destination hero.
  ///
  /// This is called when the route animation completes. The overlay is removed,
  /// but the destination hero continues animating from the current spring
  /// position to its final resting position. This creates a smooth "landing"
  /// effect where the hero settles into place.
  void _performHandoff() {
    _removeOverlay();

    // Stop listening for target updates
    if (_spec.shouldContinuouslyTrackTarget) {
      _spec.controllingHero._motionController
          ?.removeListener(_onMotionControllerUpdate);
    }

    final controller = _spec.controllingHero._motionController;

    if (controller == null) return;

    // Use the tracked target location (which may have been updated during
    // the flight) to ensure the handoff animates to the correct final position.
    final targetLocation = _currentTargetLocation ?? _spec.toHeroLocation;

    _spec.fromHero._completeRouteTransition(
      controller: controller,
      target: targetLocation,
    );
    _spec.toHero._completeRouteTransition(
      controller: controller,
      target: targetLocation,
    );
  }

  // ---------------------------------------------------------------------------
  // Animation Status Handlers
  // ---------------------------------------------------------------------------

  void _onRouteAnimationStatusChanged(AnimationStatus status) {
    if (_spec.isUserGestureTransition) return;

    if (status.isAnimating) return;

    _spec.routeAnimation.removeStatusListener(_onRouteAnimationStatusChanged);
    _routeAnimationComplete = true;
    _performHandoff();
    _endFlightIfBothAnimationsComplete();
  }

  void _onSpringAnimationStatusChanged(AnimationStatus status) {
    if (_spec.isUserGestureTransition) return;

    if (status.isAnimating) return;

    _springAnimationComplete = true;
    _endFlightIfBothAnimationsComplete();
  }

  void _endFlightIfBothAnimationsComplete() {
    if (_springAnimationComplete && _routeAnimationComplete) {
      onEnd();
    }
  }

  // ---------------------------------------------------------------------------
  // Heroine Disposal
  // ---------------------------------------------------------------------------

  /// Lets the heroines of [spec] report to this flight when they are disposed.
  void _attachTo(_FlightSpec spec) {
    spec.fromHero._flight = this;
    spec.toHero._flight = this;
  }

  void _detachFrom(_FlightSpec spec) {
    for (final heroine in [spec.fromHero, spec.toHero]) {
      if (heroine._flight == this) heroine._flight = null;
    }
  }

  /// Called as one of this flight's heroines is disposed, for example a list
  /// item scrolled away while the flight back to it is still landing.
  ///
  /// Cuts the flight short if it still needs [heroine]: the shuttle builds
  /// from both heroines until the route animation completes, and the spring
  /// runs on the controlling heroine's ticker until it has landed. Disposing
  /// that ticker never reports the spring as done, so the flight would never
  /// end, and the next flight with its tag would try to divert it.
  void _onHeroineDisposed(_HeroineState heroine) {
    if (_routeAnimationComplete && heroine != _spec.controllingHero) return;
    onEnd();
  }

  // ---------------------------------------------------------------------------
  // Overlay Building
  // ---------------------------------------------------------------------------

  /// Builds the overlay widget showing the flying hero.
  Widget _buildOverlay(BuildContext context) {
    final shuttle = _spec.shuttleBuilder(
      context,
      _spec.routeAnimation,
      _spec.direction,
      _spec.fromHero.context,
      _spec.toHero.context,
    );

    final controller = _spec.controllingHero._motionController;

    if (controller == null) return shuttle;

    return AnimatedBuilder(
      animation: _spec.routeAnimation,
      builder: (context, child) => Positioned(
        top: controller.value.boundingBox.center.dy -
            controller.value.boundingBox.size.height / 2,
        left: controller.value.boundingBox.center.dx -
            controller.value.boundingBox.size.width / 2,
        width: controller.value.boundingBox.size.width,
        height: controller.value.boundingBox.size.height,
        // TODO(timcreatedit): rotate here
        child: child!,
      ),
      child: IgnorePointer(
        // TODO(timcreatedit): allow configuring this
        child: shuttle,
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Disposal
  // ---------------------------------------------------------------------------

  /// Disposes of this flight controller and cleans up resources.
  void dispose() {
    // Clean up continuous target tracking
    if (_spec.shouldContinuouslyTrackTarget) {
      _spec.controllingHero._motionController
          ?.removeListener(_onMotionControllerUpdate);
    }

    // A flight cut short must not hand off once its route animation ends.
    _spec.routeAnimation.removeStatusListener(_onRouteAnimationStatusChanged);
    _detachFrom(_spec);

    _spec.toHero._endFlight();
    _spec.controllingHero._disposeMotionController();

    _spec.dispose();

    if (overlayEntry != null) {
      _removeOverlay();
    }
  }

  void _removeOverlay() {
    overlayEntry?.remove();
    overlayEntry?.dispose();
    overlayEntry = null;
  }
}
