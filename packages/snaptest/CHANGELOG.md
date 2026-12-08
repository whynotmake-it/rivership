## 1.0.0-dev.10

 - **PERF**(snaptest): speed up video recording with single-pass capture and faster encoding (#453).

## 1.0.0-dev.9

 - **FEAT**: Add `VideoEncoding.gif({int maxColors = 256})` to record videos as looping animated GIFs (resampling frame rates above 50 fps to 50 fps for browser compatibility) (#433).


## 1.0.0-dev.8

 - **FIX**: Restore the test's own window size, pixel ratio, and padding after device `snap()` calls and `TestDevicesVariant` runs without leaving a pinned surface size override (#428).


## 1.0.0-dev.7

 - **BREAKING** **FEAT**: Replace the video pointer painter with a stateful widget overlay (`SnapVideoSettings.overlay` / `SnapPointerOverlay`) for smooth animated pointer indicators in recorded videos (#393).
 - **DOCS**: Resolve doc/code contradictions, reorganize video pitfalls and limits, and standardize dartdocs (#370, #421).

## 1.0.0-dev.6

 - **PERF**(snaptest): stream raw video frames without PNG spooling (#340).

    * perf(snaptest): stream raw video frames with bounded backpressure
    
    * feat(snaptest): record real shadows and visible quick taps
    
    ---------

 - **FIX**(snaptest): constrain characters for publish validation (#342).
 - **FEAT**(snaptest): support font family aliases (#341).

    * feat(snaptest): register reusable font family aliases
    
    * perf(snaptest): retain the no-op font-loading fast path
    
    * test(snaptest): keep parallel setup from deleting active artifacts
    
    ---------


## 1.0.0-dev.5

 - **FEAT**: record widget-test interactions as videos.

    Capture observed test frames or smooth demo animations as H.264/MP4 or
    alpha-capable VP9/WebM, with optional device frames and pointer indicators.
    Video recording requires FFmpeg on `PATH` and
    `SnaptestWidgetsFlutterBinding` installed before any other binding use.

## 1.0.0-dev.4

 - **CHORE**: license this release under Apache-2.0 and document the adapted
   and modified Spot v0.18.0 font-loading portions. Earlier published archives
   remain unchanged and retain the license notices shipped in those archives;
   their MIT notice does not license this release.

## 1.0.0-dev.3

> Note: This release has breaking changes.

 - **BREAKING** **FIX**: always load all images.

## 1.0.0-dev.2

> Note: This release has breaking changes.

 - **BREAKING** **REFACTOR**: remove `renderImages` from snaptest settings, always precache and render them.
 - **BREAKING** **REFACTOR**: move `captureImage` into extensions on `Finder` and `Element`.

## 1.0.0-dev.1

> Note: This release has breaking changes.

 - **FIX**: make sure `loadFonts` can be called before test execution.
 - **FIX**: don't force reset platform override to null after test.
 - **FIX**: always tear down global settings correctly.
 - **FEAT**: `snap.andGolden` now returns both files separately in a record.
 - **FEAT**: export cleanSnaps function for programmatic snapshot cleanup.

    Add cleanSnaps() as a public API to allow users to clean screenshots
    programmatically from their tests.

 - **FEAT**: add automatic counter to prevent overwriting snapshots.

    When snap() is called multiple times without a name, filenames now include
    a counter suffix (_2, _3, etc.) to prevent overwriting.

 - **DOCS**: document font loading.
 - **BREAKING** **REFACTOR**: remove devices and orientations from SnaptestSettings.

    Move device iteration responsibility to TestDevicesVariant and add
    explicit device/orientation parameters to snap(). This eliminates the
    duplicate concept of device configuration in both settings and variant.
    
    
    orientations. Use TestDevicesVariant for multi-device testing or pass
    device/orientation directly to snap(). snap() now returns Future<File>
    instead of Future<List<File>>.

 - **BREAKING** **REFACTOR**: replace WidgetTesterDevice with null to leave view unchanged.

    - The devices parameter is now a Set<DeviceInfo?> instead of List<DeviceInfo>
    - Remove any imports of WidgetTesterDevice
    
    Unlike the previous WidgetTesterDevice which represented a default test environment, null now simply leaves the view in whatever state it's currently in without any modifications. This allows for more flexible testing scenarios where users have pre-configured their view.

 - **BREAKING** **REFACTOR**: rename TestOnDevices to TestDevicesVariant and extend ValueVariant.
 - **BREAKING** **FEAT**: make Cupertino font loading on macOS opt-in.
 - **BREAKING** **FEAT**: default `SnaptestSettings.global` to be fully rendered and add `SnaptestSettings.goldens`.
 - **BREAKING** **FEAT**: simplify syntax from `snap(matchToGolden: true)` to `snap.golden()` and `snap.andGolden()`.
 - **BREAKING** **FEAT**: render blocked text with tighter boxes and paragraphs.

## 0.3.0

> Note: This release has breaking changes.

 - **BREAKING** **FEAT**: disable anti-aliasing on blocked text painting for better consistency.

## 0.2.3+1

 - **FIX**: `snap` with `from:` did not work in goldens.

## 0.2.3

 - **FEAT**: add `TestOnDevice` variant, so you can quickly simulate multiple devices in widget tests.

## 0.2.2+1

 - **DOCS**: remove outdated font loading section from README.

## 0.2.2

 - **FEAT**: improve font loading drastically.

    - Remove dependency on spot package
    - Load actual SFPro fonts on macOS if you have them installed, otherwise
      print a warning and fall back to Roboto.
    - Allow calling `snap()` from within `runAsync`, even with font loading.


## 0.2.1

 - Graduate package to a stable release. See pre-releases prior to this version for changelog entries.

## 0.2.1-dev.0

 - **FEAT**: add sequence animations to motor.
 - **FEAT**: add TrimmedMotion as a way to take subsets of any motion.

## 0.2.0

> Note: This release has breaking changes.

 - **REFACTOR**: rename `SnaptestSettings.full` to `SnaptestSettings.rendered`.
 - **FEAT**: add `loadFontsAndIcons()` and recommend adding it to `flutter_test_config.dart`.
 - **FEAT**: support passing orientations to settings.
 - **DOCS**: added banner as screenshot to pubspec.
 - **DOCS**: updated banner with new settings.
 - **DOCS**: document `snapTest` function in README.
 - **DOCS**: documented flutter_test_config usage.
 - **DOCS**: document new orientations.
 - **BREAKING** **REFACTOR**: move pathPrefix to settings.
 - **BREAKING** **REFACTOR**: renamed the default test tag to `snaptest`.
 - **BREAKING** **REFACTOR**: removed `appendDeviceName` in favor of `alwaysAppendDeviceName` and `alwaysAppendOrientation`.

## 0.1.0

 - **FEAT**: skip drawing paragraphs in golden canvas for cleaner images (#144).
 - **FEAT**: support golden comparison (#142).

## 0.1.0-dev.3

 - **DOCS**: update banner image (#140).

## 0.1.0-dev.2

 - **FEAT**: allow include device frame (#137).

## 0.1.0-dev.1

## 0.1.0

- feat: initial commit 🎉
