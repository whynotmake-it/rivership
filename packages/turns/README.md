# turns

Scroll views built for Flutter chat apps, plus an incremental streaming markdown
parser.

[Try the interactive gallery in your browser](https://whynotmake-it.github.io/rivership/#/turns).

![Five chats playing at once: a prompt pinned while its answer streams, a jump to a message far back, a message held still while previews load above and below it, Markdown rendering as it streams, and a sent message flying into place.](doc/turns_bento.gif)

> `turns` builds on [Motor](https://pub.dev/packages/motor) 2.0. Its API may
> still change before `1.0.0`.

## Install

```sh
flutter pub add turns
```

## The idea

A chat grows at both ends while you read it: older messages load above, new
messages and streaming replies arrive below. `ListView` measures scroll position
from the top, and `ListView(reverse: true)` measures from the bottom, so one end
always pushes the message you are reading.

`TurnScrollView` measures from a message in the middle using Flutter's
`Viewport(center:)`, so either end can grow without moving what is on screen.

![Side-by-side comparison of ListView, reversed ListView, and TurnScrollView after older messages load above: ListView shifts the outlined message down by 210 px, while reversed ListView and TurnScrollView shift it 0 px.](doc/readme/both_ends.png)

*The same chat after older messages load above: `ListView` moved the outlined
message 210 px; `reverse: true` and `TurnScrollView` moved it 0 px.*

## What you get

### Pin the prompt

Pass `pinnedId` to keep the active prompt at the top while the reply streams in
below. `TurnScrollView` reserves trailing space after the list instead of moving
items between slivers, so widget `State` is preserved. Tune `anchorConfig`
(`TurnAnchorConfig`) with `alignment` and `minTrailingFraction` (default `0.5`,
which keeps at least half the viewport open below a tall prompt).

![Side-by-side comparison of reversed ListView and TurnScrollView with pinnedId during a streaming reply: reversed ListView loses the question after 6.1 seconds, while TurnScrollView keeps it pinned at the top with reserved space below.](doc/readme/pin_the_prompt.png)

*A reversed `ListView` lost the question after about 6 s; `TurnScrollView` keeps
it at the top and reserves room below for the answer.*

```dart
anchorConfig: const TurnAnchorConfig(
  alignment: 0,
  minTrailingFraction: 0.5,
),
```

### Follow the bottom

Set `followBottom: true` to stay at the bottom as new messages or streaming
tokens arrive. With `pinnedId`, the prompt pins first and the view follows once
the reply outgrows the screen. Any user scroll lets go right away, and coming to
rest at the bottom (or calling `scrollToBottom`) re-arms it.

### Hold your place

The message in the middle of the screen stays put when images
load, link previews expand, or other messages change size, come or go: what
changes above it grows upward, and what changes below it grows downward. That
holds at rest and under a finger, in a fling, a bounce or an animation. Move
the line with `holdReadingAt` (`0.0` is the top of the screen, `1.0` the
bottom). With `null` the line is the top edge: only what changes off screen is
made up for. The reading line applies even at the bottom and when the
whole list fits on screen. For chats that should stay at the bottom as
content changes, set `followBottom: true`.

When a tap changes the layout, hold what was tapped instead of what is on the
line. `controller.hold(id)` keeps that item in place until the next scroll,
wherever it is on screen, and pauses `followBottom` like a scroll does:

```dart
onTap: () {
  controller.hold(item.id);
  setState(() => expanded = !expanded);
},
```

### Jump anywhere

`controller.scrollTo(id)` flies to any message by id, even thousands of rows
away. For long hops it recenters near the target, lays out only what lands on
screen, and animates the rest of the way on a Motor spring: at most
`maxAnimatedViewports` screens (3 by default), so it still looks like travel.

![Comparison of jumping to message 4,812 in a 10,000-message chat: ListView jumpTo built 3,951 rows in a 1,714 ms frame and landed 858 messages off, while TurnScrollView scrollTo built 43 rows with no frame over 25 ms and landed directly on 4,812.](doc/readme/jump_anywhere.png)

*10,000 messages: `ListView`'s guessed `jumpTo` built ~4,000 rows in a 1.7 s
frame and landed ~850 messages off; `scrollTo` built 43 rows, with no frame over
25 ms, and landed on the exact message.*

`scrollTo` and `scrollToBottom` return a `TurnScrollFuture`: awaiting it waits
for the spring to settle (`true` on arrival, `false` if interrupted), while
`ended` resolves as soon as the motion looks finished, so follow-ups like
highlighting a quoted message do not wait for the spring's tail.

### Sticky day headers

`TurnScrollView.sectioned` groups messages by any section key (such as a day)
and pins the active header at the top, pushing it out smoothly as the next
section arrives. One builder renders both inline and sticky headers; read
`TurnSectionHeader.isStickyOf(context)` (plus `isStuckOf`, `pushOffsetOf`, and
`slotOffsetOf`) to adapt its look, like floating a shadowed pill only while
sticky.

![TurnScrollView.sectioned chat showing a floating shadowed Thursday sticky pill at the top while inline Friday and Saturday dividers with horizontal rules scroll underneath.](doc/readme/sticky_sections.png)

```dart
sectionHeaderBuilder: (context, day) => DayPill(
  day: day,
  elevated: TurnSectionHeader.isStickyOf(context),
),
```

### Streaming markdown

`package:turns/markdown.dart` is one of the most complete streaming markdown
parsers for Flutter, written in pure Dart. `MarkdownSession` splits a growing
reply at top-level block boundaries, freezes settled blocks by identity so you
can cache widgets per segment, and parses each segment lazily on first read. For
the open tail, `completeMarkdown` temporarily closes unfinished `**bold**`,
`` `code` ``, and `[links](url` so tokens never flash raw markers. Built-in
LaTeX math syntaxes (`latexMathSyntaxes`) parse `$...$` and `$$...$$` without
touching prices like `$5 and $10`.

![Streaming markdown reply containing a list, YAML code block, and in-progress table, with a comparison bar below showing 74k characters parsed for full reparse per token versus 13k for MarkdownSession with identical output.](doc/readme/streaming_markdown.png)

*Over one reply: reparsing every token parsed ~74k characters vs ~13k with
`MarkdownSession`, with the same output.*

```dart
final session = MarkdownSession(
  parse: (source) => parseMarkdown(source, inlineSyntaxes: latexMathSyntaxes),
);
final doc = session.update(streamedText, streaming: true);
```

### Also included

- Open at any message in O(1) with `initialItemId`, without laying out earlier
  items.
- 0 px prepend pagination via `TurnScrollNotification` (`leadingExtent` and
  `trailingExtent`, without negative-extent math) while keeping child `State`.
- Keyboard handling with `shiftWithBottomEdge`, moving the content up with an
  opening keyboard without a one-frame flash.
- `controller.visibleItems` for read receipts.
- `controller.isAwayFromBottom` and `controller.isAutoScrolling` listenables for
  a jump-to-latest button.

## Showcases

<table>
  <tr>
    <td align="center" width="50%">
      <img src="doc/ai_turn_pin.gif" alt="Assistant showcase with a pinned prompt, streaming markdown reply, and scroll settings" width="240" /><br />
      <b>Assistant</b><br />
      Pinned prompt, streaming markdown, and live scroll settings.
    </td>
    <td align="center" width="50%">
      <img src="doc/channel_sections.gif" alt="Team chat showcase with 6,000 messages: sticky day headers, search jumping to matches, an unread divider, and the whole team answering a question at once" width="240" /><br />
      <b>Channel (6,000 messages)</b><br />
      Search that flies to every match, sticky days, an unread divider, and a team that answers live.
    </td>
  </tr>
</table>

## `TurnScrollView` vs `CustomTurnScrollView`

Use `TurnScrollView` or `TurnScrollView.sectioned` for almost every chat,
messaging, and AI timeline, including 10,000+ message channels with sticky date
headers. Reach for `CustomTurnScrollView` + `SliverTurnList` only for bounded
feeds (like onboarding flows or detail views) where you genuinely need arbitrary
Flutter slivers such as a collapsing `SliverAppBar` or an inline `SliverGrid`.

| | `TurnScrollView` / `.sectioned` | `CustomTurnScrollView` + `SliverTurnList` |
| --- | --- | --- |
| Best for | Chat, messaging, and AI timelines of any size | Bounded feeds needing custom Flutter slivers |
| Viewport | Bidirectional `Viewport(center:)` | Forward-only `Viewport` (starts at sliver 0) |
| O(1) open at `initialItemId` | Yes, no earlier items laid out | No, walks from sliver 0 |
| Prepend above viewport | 0 px shift, child `State` kept | Shifts scroll position |
| Sticky section headers | Built in via `TurnScrollView.sectioned` | Manual (`SliverMainAxisGroup` + `SliverPersistentHeader`) |
| Arbitrary slivers | `leadingSlivers` and `tailSliver` only | Full sliver composition (`SliverAppBar`, `SliverGrid`, etc.) |

## Quick start

### 1. AI assistant turn pinning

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

Drive a jump-to-bottom button from the controller's listenables:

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

### 2. Sectioned messaging feed and top pagination

```dart
NotificationListener<TurnScrollNotification>(
  onNotification: (notification) {
    if (!notification.isProgrammatic && notification.leadingExtent < 160) {
      loadOlderPage();
    }
    return false;
  },
  child: TurnScrollView<DateTime>.sectioned(
    controller: controller,
    itemCount: messages.length,
    itemId: (i) => messages[i].id,
    sectionId: (i) => messages[i].day,
    initialItemId: deepLinkedMessageId,
    sectionHeaderBuilder: (context, day) => DatePill(day),
    itemBuilder: (context, i) => MessageBubble(messages[i]),
  ),
);
```

Jump to a quoted message and follow up as soon as the motion looks done (or
await `flight` itself to wait until the spring rests):

```dart
final flight = controller.scrollTo(quotedMessageId, alignment: 0.25);
if (await flight.ended && mounted) {
  highlightMessage(quotedMessageId);
}

final settled = await flight;
```

### 3. Composing native Flutter slivers (bounded feeds)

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

### 4. Incremental streaming markdown

```dart
final session = MarkdownSession();
final doc = session.update(streamedText, streaming: true);

// Cache widgets for doc.stable by segment.id; only doc.pending is reparsed.
```

## Libraries

- `package:turns/turns.dart`: full public API (scroll and markdown).
- `package:turns/scroll.dart`: `TurnScrollView`, `TurnScrollView.sectioned`,
  `TurnSectionHeader`, `TurnSectionHeaderData`, `TurnSectionHeaderBuilder`,
  `CustomTurnScrollView`, `SliverTurnList`, `SliverTurnStage`,
  `TurnAnchorConfig`, `TurnScrollController`, `TurnScrollFuture`,
  `TurnVisibleItems`, `TurnScrollNotification`, `TurnScrollScope`,
  `TurnScrollItem`, `defaultTurnAutoScrollMotion`.
- `package:turns/markdown.dart`: `MarkdownSession`, `MarkdownDocument`,
  `MarkdownSegment`, `parseMarkdown`, `completeMarkdown`, `markdownBoundary`,
  `latexMathSyntaxes`, `DisplayMathSyntax`, `InlineMathSyntax`.

## Running the example gallery

The example app is a seven-chapter course comparing `ListView` and
`TurnScrollView` side by side, then three showcases:

```sh
cd packages/turns/example
flutter run
```

## Thanks

A big shoutout to [Matej Knopp](https://x.com/MatejKnopp). His
[`super_sliver_list`](https://pub.dev/packages/super_sliver_list) showed how a
Flutter list can jump anywhere in thousands of items it hasn't laid out yet, and
it inspired much of how `turns` scrolls.
