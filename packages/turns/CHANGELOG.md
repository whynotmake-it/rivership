## 0.1.0-dev.1

First preview of `turns` — turn-anchored scroll views and incremental streaming markdown parsing for Flutter chat and AI interfaces, built on [Motor](https://pub.dev/packages/motor) 2.0 pre-releases.

### Scroll (`package:turns/scroll.dart`)

 - **FEAT**: Add `TurnScrollView` and `TurnScrollView.sectioned` — bidirectional `Viewport(center:)` timelines with O(1) open at bottom or any `initialItemId`, `0.0px`-shift prepend pagination, viewport-sized far jumps, steady scrollbar extent estimation, synchronous keyboard-inset anchoring, and sticky push-up section headers (`isPinned`).
 - **FEAT**: Add `SliverTurnStage` and `TurnAnchorConfig` for single-pass active-turn pinning with zero-fight disengagement on user scroll.
 - **FEAT**: Add `TurnScrollController`, `TurnScrollFuture` (with `ended` for perceived motion completion before the spring settles), `TurnScrollNotification`, `TurnScrollScope`, `TurnScrollItem`, and `defaultTurnAutoScrollMotion`.
 - **FEAT**: Add `CustomTurnScrollView` and `SliverTurnList` for composing arbitrary Flutter slivers (`SliverAppBar`, `SliverGrid`, `SliverPersistentHeader`) with Motor-driven offscreen `scrollTo` and `scrollToBottom`.

### Streaming markdown (`package:turns/markdown.dart`)

 - **FEAT**: Add `MarkdownSession`, `MarkdownDocument`, `MarkdownSegment`, `parseMarkdown`, `completeMarkdown`, `markdownBoundary`, and pure-Dart LaTeX math inline syntaxes (`latexMathSyntaxes`, `DisplayMathSyntax`, `InlineMathSyntax`).
