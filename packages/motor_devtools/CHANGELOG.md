## 0.1.0

 - Graduate package to a stable release. See pre-releases prior to this version for changelog entries.

 - **DOCS**(motor_devtools): drop the pre-release notice.

## 0.1.0-dev.2

 - Update a dependency to the latest release.

## 0.1.0-dev.1

 - **DEPS**: Update `motor` to `^2.0.0-dev.1`.

## 0.1.0-dev.0

First preview of `motor_devtools`. Works with [Motor](https://pub.dev/packages/motor) 2.0 pre-releases.

- **FEAT**: Add `MotorDevTools`, a draggable floating bubble that opens a live list of every Motor controller in your app.
- **FEAT**: Pause, replay, scrub, and slow down individual controllers or `MotorInspectionScope` groups without changing Flutter's global `timeDilation`.
- **FEAT**: Live motion override and spring duration × bounce tuner with copyable Dart code.
- **FEAT**: Add `MotorTimeline`, a read-only embeddable timeline widget for docs and demos.
- **FEAT**: Disabled in release builds by default; pass `--dart-define=MOTOR_DEVTOOLS=false` to strip the tools from a build.
