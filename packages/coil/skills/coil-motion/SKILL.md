---
name: coil-motion
description: Design, tune, and verify interruptible motion in Flutter Coil interfaces. Use for springs, reveals, animated size or content changes, hover transitions, Motor tracks, frame-rate limits, or reduced motion.
---

# Give each movement a job

Explain the change in one sentence. If motion doesn't help someone follow a change, leave it still. Use the built-in response first: a `CoilButton` already animates loading and a `CoilField` already opens room for an error. Don't animate their parents again.

For a toolbar, wrap adjacent `CoilTooltip`s in `CoilTooltipGroup`. The shared bubble follows the pointer with a pull toward each button's center. Use `follow: CoilTooltipFollow.trigger` for a stationary hint or `.pointer` for a precise position on a long rail. Always give the underlying button its own name.

## Storyboard the interruption too

Write the beats in terms of user actions and state, not elapsed milliseconds. For a daily summary preference:

| Trigger | What moves | What stays put |
| --- | --- | --- |
| Enable | Thumb travels; the explanation opens beneath it. | Label and switch stay anchored. |
| Disable mid-flight | Thumb and explanation turn back from where they are. | No delayed callback can reopen it. |
| Reduce motion | Thumb and room snap; the explanation can fade. | The words and switch state still convey the setting. |

```dart
import 'package:coil/coil.dart';
import 'package:flutter/widgets.dart';

Widget summarySetting(
  BuildContext context,
  bool enabled,
  ValueChanged<bool> onChanged,
) => Column(
  mainAxisSize: MainAxisSize.min,
  crossAxisAlignment: CrossAxisAlignment.start,
  children: [
    CoilSwitch(
      value: enabled,
      onChanged: onChanged,
      label: const Text('Daily summary'),
    ),
    CoilPresentSlot(
      gap: CoilTheme.metricsOf(context).gap,
      child: enabled
          ? Text(
              'Sent each morning by email.',
              style: CoilTheme.textOf(context).muted.caption,
            )
          : null,
    ),
  ],
);
```

Keep the slot mounted and rebuild from the new value immediately. Its gap leaves with the text. For **replacement**, give the child of `CoilSizeSwitcher` a key tied to content identity. For **first arrival**, group related panels in `CoilReveal`, leaving navigation outside. Don't key by time or replay a stagger as each lazy row scrolls into view.

## Tune one thing at a time

1. Compare springs on the Coil catalog's Motion page. Read `CoilTheme.motionOf(context)`, not the raw theme's `motion`: it respects reduced motion. Use `quick` for small feedback, `standard` for precise travel, `gentle` for large surfaces, `fade` for opacity and color. Use exit tokens for dismissal.
2. Compare the same gesture with one change. To test a faster thumb, pass `motions: {CoilSwitchTrack.thumb: CoilTheme.motionOf(context).quick}` to that switch. Leave the tint alone. If this fixes a repeated problem, move the map into `CoilSwitchStyle` via `withComponentStyle`. Keep `motion` (tokens) distinct from `motions` (individual tracks). Check track names in the resolved package's dartdoc.
3. For custom motion, use Motor's motion builders or `TrackBuilder` (`TrackStep.loop` for a loop). Add `motor` as a direct dependency if importing it. Avoid timers for choreography and bare `AnimationController`s. Stop decorative loops under reduced motion; write “Searching…” so status survives a still frame.

## Replay before shipping

Toggle twice before settling. Check for jumps, stale gaps and disappearing controls that still take focus. Resize mid-transition: content changes can spring, external constraints should not lag. Compare normal playback with `TickerRateScope(rate: TickerRate.fps(30), child: preview)` and separately with `MediaQueryData.disableAnimations` enabled. Run focused interaction tests; use bounded pumps during loops. Report the observed difference and any untested modes, not just “feels smoother”.
