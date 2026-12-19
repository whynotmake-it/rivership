## 0.1.1+2

 - **FIX**(turns): close star-led markdown blocks, aim bottom flights past sticky headers, and simplify internals (#488).

## 0.1.1+1

 - **FIX**(turns): hold the reading position through every layout (#482).
 - **FIX**(turns): compose the demo prompt fields from Coil multiline inputs.

## 0.1.1

 - **PERF**(turns): lay out about one screen a frame however far a frame scrolls (#467).
 - **FIX**(turns): stop streamed Markdown from flashing blocks and raw markers (#466).
 - **FEAT**(turns): redesign the channel example as a busy team chat (#471).
 - **DOCS**(turns): thank Matej Knopp for super_sliver_list and the inspiration (#472).
 - **DOCS**(turns): show five chats playing at once at the top of the README (#470).

## 0.1.0

First release of `turns`: turn-anchored scroll views and incremental streaming markdown parsing for Flutter chat and AI interfaces, built on [Motor](https://pub.dev/packages/motor) 2.0.

### Scroll (`package:turns/scroll.dart`)

 - **FEAT**: Add `TurnScrollView` and `TurnScrollView.sectioned`: chat lists that open at the bottom or at any `initialItemId` in O(1), prepend history without shifting what is on screen, jump far without building the rows in between, and keep a steady scrollbar by estimating unbuilt extents from measured item heights.
 - **FEAT**: Pin the active turn with `pinnedId` and `TurnAnchorConfig`. The view reserves trailing space instead of moving items between slivers, so item `State` survives pinning, inserts, and header changes.
 - **FEAT**: Add `followBottom` to stay at the bottom while messages and streaming tokens arrive, and `holdReadingAt` to hold the message at a reading line (the middle of the screen by default) while content around it changes size: what resizes above it grows upward, and what resizes below it grows downward.
 - **FEAT**: Add sticky section headers that push each other out. `TurnSectionHeader.of(context)` (and `isStickyOf`, `isStuckOf`, `pushOffsetOf`, `slotOffsetOf`) reads their state, and `stickyHeaderTopOffset` places them.
 - **FEAT**: Add `TurnScrollController` with `scrollTo` and `scrollToBottom`, which return a `TurnScrollFuture` (with `ended` for when the motion looks finished, before the spring settles), and `maxAnimatedViewports` to set how many screens a far jump visibly travels, plus `TurnScrollNotification`, `TurnScrollScope`, `TurnScrollItem`, `SliverTurnStage`, and `defaultTurnAutoScrollMotion`.
 - **FEAT**: Add `CustomTurnScrollView` and `SliverTurnList` for mixing chat lists with other slivers (such as `SliverAppBar` or `SliverPersistentHeader`) while keeping offscreen `scrollTo` and `scrollToBottom`.
 - **FEAT**: Add opt-in keyboard-inset scroll shifting via `shiftWithBottomEdge`.

### Flight (`package:turns/turns.dart`)

 - **FEAT**: Add `TurnFlight` and `TurnFlightCarrier` to fly composer text into the message it becomes.

### Streaming markdown (`package:turns/markdown.dart`)

 - **FEAT**: Add `MarkdownSession`, `MarkdownDocument`, `MarkdownSegment`, `parseMarkdown`, `completeMarkdown`, `markdownBoundary`, and pure-Dart LaTeX math syntaxes (`latexMathSyntaxes`, `DisplayMathSyntax`, `InlineMathSyntax`). Segments parse lazily on first read.
