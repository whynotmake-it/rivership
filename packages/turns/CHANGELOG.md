## 0.1.0

> Note: This release has breaking changes.

 - Graduate package to a stable release. See pre-releases prior to this version for changelog entries.

 - **DOCS**(turns): drop the pre-release notice and install the stable release.
 - **BREAKING** **FEAT**(turns): hold the reading line mid-screen, and set how far far jumps animate (#464).

## 0.1.0-dev.4

 - **FEAT**(turns): fly composer text into its message with TurnFlight (#460).
 - **FEAT**(turns): animate new messages and photo loads in the example chapters (#459).

## 0.1.0-dev.3

 - **PERF**(turns): incremental extent append and pixel-space scroll settle tolerance (#452).
 - **FIX**(turns): run scroll flights at vsync rate inside TickerRateScope (#447).
 - **FEAT**(turns): redesign the example as a guided course, fix two scroll bugs, rewrite docs (#456).
 - **FEAT**(coil): lazy MarkdownSegment parsing and SliverCoilMarkdown (#450).
 - **FEAT**(turns): reading position and visibleItems fixes (#445).

## 0.1.0-dev.2

> Note: This release has breaking changes.

 - **BREAKING** **FEAT**: Replace the section header `isPinned` parameter with context-scoped `TurnSectionHeader` (`TurnSectionHeader.of(context)` / `maybeOf`) and add `stickyHeaderTopOffset` (#439).
 - **BREAKING** **FEAT**: Make keyboard-inset scroll shifting opt-in via `shiftWithBottomEdge` (#439).
 - **FEAT**: Pin turns by reserving trailing space in a single forward list instead of splitting slivers, preserving item `State` across pin/unpin, mid-list inserts, section header changes, and sticky toggles (#439).
 - **FEAT**: Add spring-driven `followBottom` and a unified anchor engine to `TurnScrollView` and `CustomTurnScrollView` (#439).
 - **FEAT**: Estimate unbuilt scroll extents from per-item measured heights (`O(log n)` Fenwick tree) for steady scrollbars and accurate jump targets (#439).
 - **FEAT**: Report overscroll and metrics changes through `TurnScrollNotification`, and hide internal scroll engine types from public libraries (#439).
 - **FIX**: Keep stable `MarkdownSession` segments when fenced code blocks contain link-definition-like lines (#439).

## 0.1.0-dev.1

First preview of `turns` — turn-anchored scroll views and incremental streaming markdown parsing for Flutter chat and AI interfaces, built on [Motor](https://pub.dev/packages/motor) 2.0 pre-releases.

### Scroll (`package:turns/scroll.dart`)

 - **FEAT**: Add `TurnScrollView` and `TurnScrollView.sectioned` — bidirectional `Viewport(center:)` timelines with O(1) open at bottom or any `initialItemId`, `0.0px`-shift prepend pagination, viewport-sized far jumps, steady scrollbar extent estimation, synchronous keyboard-inset anchoring, and sticky push-up section headers (`isPinned`).
 - **FEAT**: Add `SliverTurnStage` and `TurnAnchorConfig` for single-pass active-turn pinning with zero-fight disengagement on user scroll.
 - **FEAT**: Add `TurnScrollController`, `TurnScrollFuture` (with `ended` for perceived motion completion before the spring settles), `TurnScrollNotification`, `TurnScrollScope`, `TurnScrollItem`, and `defaultTurnAutoScrollMotion`.
 - **FEAT**: Add `CustomTurnScrollView` and `SliverTurnList` for composing arbitrary Flutter slivers (`SliverAppBar`, `SliverGrid`, `SliverPersistentHeader`) with Motor-driven offscreen `scrollTo` and `scrollToBottom`.

### Streaming markdown (`package:turns/markdown.dart`)

 - **FEAT**: Add `MarkdownSession`, `MarkdownDocument`, `MarkdownSegment`, `parseMarkdown`, `completeMarkdown`, `markdownBoundary`, and pure-Dart LaTeX math inline syntaxes (`latexMathSyntaxes`, `DisplayMathSyntax`, `InlineMathSyntax`).
