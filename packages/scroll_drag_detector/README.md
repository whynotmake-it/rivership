# Scroll Drag Detector

[![Pub Version](https://img.shields.io/pub/v/scroll_drag_detector)](https://pub.dev/packages/scroll_drag_detector)
[![Coverage](./coverage.svg)](./test/)
[![lints by lintervention][lintervention_badge]][lintervention_link]
[![Bluesky](https://img.shields.io/badge/Bluesky-0285FF?logo=bluesky&logoColor=fff)](https://bsky.app/profile/i.madethese.works)

A drag gesture detector that coordinates with nested scroll views — picking up overscroll at the boundary so you can build draggable sheets, drawers, and swipe-to-dismiss routes in Flutter.

## Installation

```sh
flutter pub add scroll_drag_detector
```

## Usage

`ScrollDragDetector` takes the same drag callbacks as a `GestureDetector`, each with one extra flag for whether a scrollable is involved. What it drags rests somewhere: a sheet fully open, a drawer closed. At rest, a scrollable child keeps the gesture.

Name the directions a gesture on a scrollable can pull it away from rest in. A sheet that is dragged down to dismiss sets only `down`:

```dart
ScrollDragDetector(
  down: ScrollDragHandoff.gestureStart,
  onVerticalDragUpdate: (details, wouldScroll) {
    // Move the sheet by details.primaryDelta.
  },
  onVerticalDragEnd: (details, willScroll) {
    // Settle or dismiss the sheet, unless willScroll: then the list has
    // taken the gesture back and the sheet is at rest.
  },
  child: ListView(children: items),
)
```

The scrollable always scrolls first. A `ScrollDragHandoff` says when it gives way at its edge:

- `gestureStart`: only when the gesture also began at that edge, as in an iOS sheet.
- `continuous`: as soon as it reaches the edge, in the middle of a gesture too.

A direction you leave out stays with the scrollable.

### Coming back to rest

Coming back is not configured. While what you drag is away from rest, movement toward rest drags it before the scrollable moves. Once it is back, the scrollable takes over again within the same gesture, and `onVerticalDragEnd` fires with `willScroll: true`.

By default the detector assumes what you drag follows the pointer, so it is back at rest when the pointer is back where the drag began. Tell it where the dragged widget really is when that doesn't hold:

```dart
ScrollDragDetector(
  down: ScrollDragHandoff.gestureStart,
  // Positive below rest, negative above, zero at rest.
  verticalOffsetFromRest: () => sheetTop - openSheetTop,
  // ...
)
```

Set `verticalOffsetFromRest` or `horizontalOffsetFromRest` when what you drag:

- moves less than the pointer (it resists, clamps or snaps), or
- can be away from rest when a gesture starts, such as a sheet at half height or one caught while it settles.

Only the sign is read, so any unit works. The detector calls it on every pointer move, so nothing needs to rebuild when the answer changes. On an update whose `wouldScroll` is true, don't move past rest unless that direction has a handoff too.

### Migrating from 0.1

`scrollableCanMoveBack` and `onlyDragWhenScrollWasAtTop` are gone:

- `onlyDragWhenScrollWasAtTop: true` is `down: ScrollDragHandoff.gestureStart`, and `false` is `down: ScrollDragHandoff.continuous`.
- `scrollableCanMoveBack` has no replacement. The detector tracks it, or reads it from `verticalOffsetFromRest`.

### Overriding child scroll behavior

When a child overrides its `ScrollBehavior`, wrap it in `ScrollDragBehavior` so the detector can still pause scrolling during a drag:

```dart
ScrollConfiguration(
  behavior: ScrollDragBehavior(
    parent: const ScrollBehavior().copyWith(scrollbars: false),
  ),
  child: ListView.builder(itemBuilder: buildItem),
)
```

`ScrollDragBehavior` also works with per-view overrides such as `CustomScrollView(scrollBehavior: ScrollDragBehavior(parent: customBehavior))`. It preserves your settings (including `copyWith(...)` overrides) and delegates unchanged when no ancestor detector is present.

### Content with its own drags

`ScrollDragDetector` competes in the gesture arena like a `GestureDetector`, so its axis drag wins over a descendant pan — meaning a sheet, drawer, or swipe-back route can steal drags from a map, canvas, or draggable card. Wrap that content in `ExcludeScrollDrag` so drags starting inside it are ignored by ancestor detectors on the excluded axes. Any detectors inside `ExcludeScrollDrag` keep working as usual.

```dart
// A map inside a sheet.
ExcludeScrollDrag(child: MapView())

// A draggable card inside a drawer.
ExcludeScrollDrag(child: DraggableCard())

// Any draggable canvas inside a swipe-back route.
ExcludeScrollDrag(child: Whiteboard())
```

Pass `axes` to exclude only specific directions — for example, a horizontal carousel inside a vertically draggable sheet:

```dart
ExcludeScrollDrag(
  axes: {Axis.horizontal},
  child: Carousel(),
)
```

[lintervention_link]: https://github.com/whynotmake-it/lintervention
[lintervention_badge]: https://img.shields.io/badge/lints_by-lintervention-3A5A40