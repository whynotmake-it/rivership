# turns

Turn-anchored scroll primitives and incremental streaming markdown parsing for
Flutter AI chat transcripts, streaming timelines, and messaging feeds.

[Try the interactive gallery in your browser](https://whynotmake-it.github.io/rivership/#/turns).

> **Pre-release:** `turns` is in active pre-release development and builds on
> [Motor](https://pub.dev/packages/motor) 2.0 pre-releases. APIs may change
> before `1.0.0`.

## Installation

```sh
flutter pub add 'turns:^0.1.0-dev.0'
```

## Demos

<table>
  <tr>
    <td align="center" width="33%">
      <img src="doc/ai_turn_pin.gif" alt="AI Assistant active-turn pinning and streaming GFM markdown" width="240" /><br />
      <b>AI Assistant</b><br />
      <code>TurnScrollView</code> with <code>pinnedId</code> pins the sent
      prompt to the top while GFM markdown streams token-by-token, with
      zero-fight disengagement on user scroll.
    </td>
    <td align="center" width="33%">
      <img src="doc/whatsapp_sections.gif" alt="WhatsApp 2,400-message sectioned timeline with floating sticky date pills" width="240" /><br />
      <b>WhatsApp Sections (2,400 msgs)</b><br />
      <code>TurnScrollView.sectioned</code> on a 2,400-message O(1) timeline
      with floating push-up date pills, <code>0.0px</code>-shift prepend
      pagination, and spring-driven jump to offscreen quoted replies.
    </td>
    <td align="center" width="33%">
      <img src="doc/slack_sections.gif" alt="Slack 3,000-message channel built with TurnScrollView.sectioned" width="240" /><br />
      <b>Slack Channel (3,000 msgs)</b><br />
      <code>TurnScrollView.sectioned</code> across 3,000 messages using
      <code>TurnSectionHeader</code> to switch between inline date hairlines and
      transparent floating pills, <code>0.0px</code>-shift prepend pagination,
      and an unread jump pill landing on the inline <code>New</code> divider.
    </td>
  </tr>
</table>

## Features

- **Bidirectional `Viewport(center:)` timelines (`TurnScrollView`)**:
  - **O(1) open** at the bottom or at any `initialItemId` without laying out earlier items. An `initialItemId` that a later page brings is waited for, and the item is held in place while what is around it settles.
  - **Viewport-sized jumps**: `scrollTo` and `scrollToBottom` across thousands of items recenter next to the target and lay out only what lands on screen. Animated flights longer than three viewports do the same, then glide the last viewport. (Picking the target is an O(log n) estimate over the extents measured so far: plain arithmetic, no layout.)
  - **`0.0px`-shift prepend pagination** with preserved child widget `State`.
  - **Turn pinning without remounts**: pass `pinnedId` and the active prompt rests at the top while blank trailing space is reserved after the list, so `maxScrollExtent` stays flat while tokens stream and no item changes sliver (or `State`) when a turn is pinned or unpinned.
  - **`followBottom`**: opt in to stay at the bottom while the user is there and content grows (a new message, a streaming reply) or shrinks, with a spring that redirects as the content keeps growing; with a `pinnedId`, the prompt pins first and the view follows once the reply outgrows the screen. Any user scroll releases it and coming to rest at the bottom re-arms it.
  - **Reading position held** (`holdReadingPosition`, on by default): scrolled up, the message you are reading stays put while images, link previews or edits resize messages around it, on either side of the split.
  - **Visible items**: `controller.visibleItems` names the first and last messages on screen above the bottom clearance, for read receipts.
  - **Honest scroll extents**: estimates for items that are not built use their measured heights, and the mean only for items never measured, so the scrollbar and jump targets stay close to the real extent after scrolling away.
  - **Zero-fight user control**: any drag, wheel, or trackpad gesture disengages auto-pinning immediately.
  - **Perceived-end futures**: `scrollTo` and `scrollToBottom` return a `TurnScrollFuture` whose `ended` completes when the motion looks finished (motor's `MotionFuture.ended`), so follow-ups don't wait for the spring to settle.
  - **Keyboard and bottom-edge anchoring** (`shiftWithBottomEdge`, opt-in): the content moves with the keyboard, the safe area or the view's own height during layout, without a 1-frame flash. Flights to the bottom land above a keyboard that is still moving.
- **Typed section headers (`TurnScrollView.sectioned`)**: inline or sticky push-up headers that read their role and position from `TurnSectionHeader` in context, scoped like `MediaQuery` (`isStickyOf`, `isStuckOf`, `slotOffsetOf`, `pushOffsetOf`; positions are only worked out once a header reads them), an optional `stuckSectionHeaderBuilder` for what the inline header shows while its sticky copy stands in for it (hidden by default, so a header never shows twice), automatic `alignment: 0` clearance (`stickyHeaderClearsContent`), a `stickyHeaderTopOffset`, and pointer pass-through (`stickyHeaderIgnoresPointer`).
- **Composable native slivers (`CustomTurnScrollView` + `SliverTurnList`)**: escape hatch for bounded feeds that need arbitrary Flutter slivers (`SliverAppBar`, `SliverGrid`, stacked `SliverPersistentHeader`s) while keeping Motor-driven offscreen `scrollTo()` and `scrollToBottom()`.
- **Pure-Dart streaming markdown (`MarkdownSession`)**: freezes settled top-level blocks by identity and repairs unfinished inline syntax (`completeMarkdown`) while tokens arrive, plus pure-Dart LaTeX math syntaxes (`latexMathSyntaxes`).

## Choosing `TurnScrollView` vs `CustomTurnScrollView`

Most production chat, messaging, and AI apps — including Slack- and
WhatsApp-scale channels with thousands of messages and sticky date pills —
should use **`TurnScrollView`** or **`TurnScrollView.sectioned`**. Reach for
**`CustomTurnScrollView` + `SliverTurnList`** only for bounded or
moderate-length feeds (like the **Onboarding** demo in `example/`) where you
genuinely need arbitrary Flutter slivers such as a collapsing `SliverAppBar` or
an inline `SliverGrid`.

| | `TurnScrollView` / `TurnScrollView.sectioned` | `CustomTurnScrollView` + `SliverTurnList` |
| --- | --- | --- |
| **Role** | **Default choice for almost all chat, messaging, and AI timelines** — including Slack/WhatsApp-scale 10,000+ message channels with sticky date headers. | **Escape hatch for bounded / moderate-length feeds** (onboarding flows, issue/ticket threads, detail views, media-rich feeds) that genuinely need arbitrary Flutter slivers. |
| **Viewport model** | Bidirectional `Viewport(center:)` | Forward-only `Viewport` (walks from sliver `0`) |
| **O(1) open at bottom or `initialItemId`** | **Yes** — opens at message `#10,000` without laying out earlier items. | **No** — walks forward from sliver `0` to reach deep targets. |
| **Prepend pagination above viewport** | **`0.0px` shift** with preserved child widget `State`, plus bidirectional `TurnScrollNotification`. | **Shifts scroll position** when prepending above the viewport. |
| **Sticky section headers** | Built-in via `TurnScrollView.sectioned` with sticky/inline styling and smooth push-up across the center seam. | Manual (`SliverMainAxisGroup` + `SliverPersistentHeader`). |
| **Arbitrary mixed slivers** | `leadingSlivers` above item `0` and `tailSliver` below the last item — **no collapsing `SliverAppBar` or `SliverGrid` inside the list**. | **Full Flutter sliver composition** (`SliverAppBar`, `SliverGrid`, stacked `SliverPersistentHeader`s). |

## Quick Start

### 1. AI Assistant Turn Pinning

```dart
final controller = TurnScrollController();

TurnScrollView<Object>(
  controller: controller,
  itemCount: messages.length,
  itemId: (i) => messages[i].id,
  pinnedId: activeUserMessageId,
  padding: EdgeInsets.fromLTRB(16, 16, 16, composerHeight + 24),
  itemBuilder: (context, i) => buildMessage(messages[i]),
);
```

React to bottom distance, programmatic flights, or active pinning without extra
scroll listeners:

```dart
ListenableBuilder(
  listenable: Listenable.merge([
    controller.isAwayFromBottom,
    controller.isAutoScrolling,
  ]),
  builder: (context, _) {
    final shown =
        controller.isAwayFromBottom.value &&
        !controller.isAutoScrolling.value;
    return shown
        ? JumpToBottomButton(onPressed: controller.scrollToBottom)
        : const SizedBox.shrink();
  },
);
```

### 2. Sectioned Messaging Feed & Top Pagination

```dart
NotificationListener<TurnScrollNotification>(
  onNotification: (notification) {
    if (!notification.isProgrammatic && notification.leadingExtent < 160) {
      loadOlderPage(); // Prepends with 0.0px shift and preserved child State
    }
    return false;
  },
  child: TurnScrollView<DateTime>.sectioned(
    controller: controller,
    itemCount: messages.length,
    itemId: (i) => messages[i].id,
    sectionId: (i) => messages[i].day,
    initialItemId: deepLinkedMessageId, // O(1) open + frame-1 sticky header
    // DatePill reads TurnSectionHeader.isStickyOf(context) to float a
    // shadowed pill while sticky.
    sectionHeaderBuilder: (context, day) => DatePill(day),
    itemBuilder: (context, i) => MessageBubble(messages[i]),
  ),
);
```

`scrollTo` and `scrollToBottom` return a `TurnScrollFuture`: a `Future<bool>`
that completes once the spring has settled (`true` on clean arrival, `false` if
interrupted by a user drag or superseded), plus `ended`, which completes as
soon as the motion's duration has passed, while the spring may still be
settling. Await `ended` to follow up when the scroll looks finished:

```dart
final flight = controller.scrollTo(quotedMessageId, alignment: 0.25);
if (await flight.ended && mounted) {
  highlightMessage(quotedMessageId);
}

// When it must have come to rest (e.g. before measuring layout):
final settled = await flight;
```

`ended` resolves `false` when the flight is interrupted (a user drag, another
`scrollTo`) and never hangs. A jump (`animate: false`, or reduced motion)
ends when it lands. A flight that retargets on the way, as offscreen rows
measure in, or a long flight that recenters and glides its last viewport,
ends with its final motion.

### 3. Composing Native Flutter Slivers (Bounded Feeds)

Use `CustomTurnScrollView` + `SliverTurnList` when a bounded or moderate-length
feed genuinely needs arbitrary Flutter slivers such as a collapsing
`SliverAppBar`, a `SliverGrid`, or stacked `SliverPersistentHeader`s:

```dart
CustomTurnScrollView(
  controller: controller,
  slivers: [
    SliverAppBar(pinned: true, expandedHeight: 160, flexibleSpace: header),
    SliverGrid.builder(gridDelegate: mediaGrid, itemBuilder: buildAttachment),
    SliverTurnList(
      key: const ValueKey('comments'),
      itemCount: comments.length,
      itemId: (i) => comments[i].id,
      itemBuilder: (context, i) => CommentRow(comments[i]),
    ),
  ],
);
```

### 4. Incremental Streaming Markdown

```dart
final session = MarkdownSession();

// As each chunk arrives:
final doc = session.update(streamedText, streaming: true);

// doc.stable segments keep identical instances across updates (cache widgets by segment.id).
// doc.pending is the only tail segment reparsed, with unfinished **bold**, `code`,
// and [links](url temporarily closed via completeMarkdown().
```

## Libraries

- `package:turns/turns.dart` — full public API (scroll + markdown).
- `package:turns/scroll.dart` — `TurnScrollView`, `TurnScrollView.sectioned`,
  `TurnSectionHeaderBuilder`, `TurnStuckSectionHeaderBuilder`,
  `CustomTurnScrollView`, `SliverTurnList`,
  `SliverTurnStage`, `TurnAnchorConfig`, `TurnScrollController`,
  `TurnScrollFuture`,
  `TurnScrollNotification`, `TurnScrollScope`, `TurnScrollItem`,
  `defaultTurnAutoScrollMotion`.
- `package:turns/markdown.dart` — `MarkdownSession`, `MarkdownDocument`,
  `MarkdownSegment`, `parseMarkdown`, `completeMarkdown`, `markdownBoundary`,
  and pure-Dart LaTeX math inline syntaxes (`latexMathSyntaxes`,
  `DisplayMathSyntax`, `InlineMathSyntax`).

## Running the Example Gallery

```sh
cd packages/turns/example
flutter run
```
