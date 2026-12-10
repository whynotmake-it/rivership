## 1.0.0-dev.3

 - Update a dependency to the latest release.

## 1.0.0-dev.2

 - Update a dependency to the latest release.

## 1.0.0-dev.1

 - **DEPS**: Update `motor` to `^2.0.0-dev.1`.

## 1.0.0-dev.0

 - **BREAKING** **DEPS**: Require `motor: ^2.0.0-dev.0`.
 - **DOCS**: Rebuild the example app on Coil with real photos (#377) and refresh README (#370, #423).

## 0.7.2+2

 - **FIX**(heroine): hide incoming page until the first flight frame (#348).

## 0.7.2+1

 - **FIX**(heroine): don't crash when diverting a flight whose hero was disposed (#346).

## 0.7.2

 - **FEAT**: add `shouldTransition` callback to `Heroine` for route-based filtering.

## 0.7.1

 - **FEAT**(heroine): add `DuplicateHeroinePolicy` to control duplicate tag behavior.

    Previously, having multiple Heroine widgets with the same tag in a
    single route subtree would always throw in debug mode. This adds a
    duplicatePolicy parameter to Heroine with three options:
    
    - `forbidden` (default): preserves the existing behavior, throwing in
      debug mode when duplicates are found.
    - `first`: silently uses the first Heroine encountered for a given tag
      and ignores subsequent duplicates.
    - `last`: uses the last Heroine encountered, overwriting previous ones.
    
    Both `first` and `last` call `_endFlight` on the discarded heroine to prevent
    it from being left hidden after a previous flight.


## 0.7.0+1

 - **FIX**: don't throw in some cases when `DragDismissable.custom` is disabled.

## 0.7.0

> Note: This release has breaking changes.

 - **REFACTOR**: greatly simplify the state management of the Heroine widget.
 - **DOCS**: update readme.
 - **BREAKING** **REFACTOR**: remove simplifications from `HeroineShuttleBuilder`.

    All convenience methods and standard wrappers have been moved to `SimpleShuttleBuilder`. If you implemented your own custom `HeroineShuttleBuilder`s before, just extend that class instead.
    This accurately reflects that not all `HeroineShuttleBuilder`s can be chained.
    Before, if you tried to chain a `HeroineShuttleBuilder.fromHero`, you would get unexpected results.

 - **BREAKING** **FEAT**: keep tickers running during the flight.

    You can set `pauseTickersDuringFlight` to `false` in your
    `Heroine` to restore the standard Flutter `Hero` behavior.


## 0.6.0+1

 - **DOCS**: document `continuouslyTrackTarget` in README.

## 0.6.0

> Note: This release has breaking changes.

 - **FIX**: transition when both `Heroine`s were in the exact same place.
 - **FEAT**: add `continuouslyTrackTarget` to `Heroine`.

    With this, a heroine can dynamically update its target position during a flight when things
    like the current `viewInsets` change.

 - **BREAKING** **FEAT**: `Heroine` will not perform any transition when a route is popped via user gesture.

## 0.5.0+3

 - Update a dependency to the latest release.

## 0.5.0+2

 - **FIX**: export `HeroineVelocity` (#199).

## 0.5.0+1

 - Update a dependency to the latest release.

## 0.5.0

 - Graduate package to a stable release. See pre-releases prior to this version for changelog entries.

## 0.5.0-dev.13

 - Update a dependency to the latest release.

## 0.5.0-dev.12

 - Update a dependency to the latest release.

## 0.5.0-dev.11

 - Update a dependency to the latest release.

## 0.5.0-dev.10

 - Update a dependency to the latest release.

## 0.5.0-dev.9

> Note: This release has breaking changes.

 - **FEAT**: add TrimmedMotion as a way to take subsets of any motion.
 - **DOCS**: update readme in heroine to reflect new changes.
 - **BREAKING** **REFACTOR**: use positional parameters for `CurvedMotion`.

## 0.5.0-dev.8

 - **FIX**: export all motor motion types from heroine.
 - **FIX**: heroine transitions flicker with flutter 3.35.

## 0.5.0-dev.7

 - Update a dependency to the latest release.

## 0.5.0-dev.6

 - Update a dependency to the latest release.

## 0.5.0-dev.5

> Note: This release has breaking changes.

 - **FIX**: removed an unnecessary rebuild for the arriving heroine (#121).
 - **FEAT**: add optional z-index to `Heroine` (#122).
 - **BREAKING** **REFACTOR**: turned `CupertinoMotion` constants into constructors so parameters can be adjusted on the fly.

## 0.5.0-dev.4

> Note: This release has breaking changes.

 - **BREAKING** **REFACTOR**: remove experimental changes from `springster` and add to new `motor` package instead (#117).
 - **BREAKING** **FEAT**: migrate to motor's Motion system and add comprehensive migration guide.
    - Support all kinds of motions, not just springs.
    - Check out the [package documentation](https://pub.dev/packages/motor) for more details on how to use the new APIs.

## 0.5.0-dev.3

> Note: This release has breaking changes.

 - **DOCS**: improved zoom transition examples.
 - **BREAKING** **FEAT**: Heroine now accepts any `Motion`, not just springs.
 - **BREAKING** **FEAT**: Add `HeroineMode`, an equivalent to `HeroMode` for Heroine.

    Heroine does not respect `HeroMode` anymore, use `HeroineMode` instead.
    This allows for better parallel use of Heroine and Hero in the same tree.


## 0.5.0-dev.2

 - **FEAT**: support nested heroines if they are not part of the same transition.
 - **FEAT**: update examples to use new motor motion APIs.
 - **DOCS**: added fullscreen gif.
 - **DOCS**: add mention to nested heroines in README.

## 0.5.0-dev.1

 - **REFACTOR**: `MotionController` now uses a single `Ticker`, which should also improve performance.
 - **FEAT**: support separate motion per dimension.

## 0.5.0-dev.0

> Note: This release has breaking changes.

 - **FEAT**: use new `Motion` based APIs from motor internally.
 - **BREAKING** **FEAT**: add `MotionConverter` API to simplify the usage of controllers.

## 0.4.0+1

 - Update a dependency to the latest release.

## 0.4.0

> Note: This release has breaking changes.

 - **FIX**: null check error when interacting really quickly (#71).
 - **FIX**: `DragDismissable.pop` calls `maybePop` to better respect the routes wishes.
 - **FEAT**: `DragDismissable` now also dismisses when drag velocity exceeds a threshold.
 - **FEAT**: `HeroineShuttleBuilder` can now be passed a `Curve` to better customize its animation.
 - **BREAKING** **REFACTOR**: Removed `DragDismissble.pop` and the default constructor of `DragDismissible` now pops the page. Use `DragDismissible.custom` if you want to pass a custom callback.
 - **BREAKING** **REFACTOR**: `Heroine` doesn't accept `HeroFlightShuttleBuilder` functions directly anymore. Use `HeroineShuttleBuilder.fromHero` to keep using your existing functions.

## 0.3.0

> Note: This release has breaking changes.

 - **FIX**: `Heroine`s now correctly dispose any Tickers they created.
 - **FEAT**: Add `FadeThroughShuttleBuilder` that fades through a given color. Try to chain it with `FlipShuttleBuilder` for cool effects.
 - **FEAT**: got rid of sleight visual jank that sometimes occured when a heroine arrived at her destination.
 - **BREAKING** **REFACTOR**: rename `SimpleSpring` to `Spring`.
 - **BREAKING** **FEAT**: support chaining `HeroineShuttleBuilder`s for more complex animations.

## 0.2.0+1

 - **FIX**: fixed example dependencies (#62).

## 0.2.0

> Note: This release has breaking changes.

 - **DOCS**: add Bluesky badge to README files across packages.
 - **BREAKING** **REFACTOR**: unified `SpringSimulationController` interface to match `AnimationController` more closely.

## 0.1.1
 - **DOCS**: added animation to README.     
 - **FEAT**: update README files with example links.
 - **FEAT**: added unified example to monorepo.
 - **FEAT**: add motor dependency and enhance Hero widget documentation.

## 0.1.0

- feat: initial commit 🎉
