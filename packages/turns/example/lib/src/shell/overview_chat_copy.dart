// The chat's lines are prose; they are not wrapped at 80 columns.
// ignore_for_file: lines_longer_than_80_chars

/// What the overview's chat says: a greeting, and three prompts with the
/// replies that stream in when you tap them.
library;

/// The first message, from the assistant.
const overviewGreeting =
    'Hey! This chat is a scripted demo built with turns, so you can see how the scroll view behaves while replies stream in. Tap one of the prompts below to try it out.';

/// A prompt you can tap, and the reply it streams.
typedef OverviewPrompt = ({String label, String prompt, String reply});

/// The prompts, in the order the chips show them.
const overviewPrompts = <OverviewPrompt>[
  (
    label: 'What is turns?',
    prompt: 'What is turns, and what problem does it solve?',
    reply: '''
`turns` is a Flutter package of scroll views built specifically for chat interfaces.

A chat view has a weird layout problem compared to a normal feed: **it grows at both ends while you read**. Older history loads in above your viewport while new replies stream in below it. Most scroll widgets assume content only grows from one end, so your reading position constantly jumps around when messages arrive or expand.

`turns` fixes that by anchoring the viewport to a message in the middle instead of the top or bottom edge. On top of that core scroll view, the package handles the messy details every chat app runs into:

- **Pinned prompts** that stay put while an AI reply fills in below.
- **Stable reading position** via `holdReadingPosition`, keeping your spot still even as images load and resize around it.
- **Fast jumps** with `scrollTo(id)`, reaching any message in a 10,000+ item chat while only building about one screen of widgets.
- **Sticky day headers** through `TurnScrollView.sectioned`, plus `MarkdownSession` for streaming markdown that parses only the last block on each token.

If you want to try it in your own app, run `flutter pub add turns`.''',
  ),
  (
    label: 'Why not ListView?',
    prompt: 'Why not just build a chat with a regular ListView?',
    reply: '''
You can get pretty far with `ListView`, right up until the scroll position starts fighting your users.

The root issue is that `ListView` measures scroll offset from one end of the list. In a normal top-down `ListView`, loading older history above pushes the message you are reading straight down the screen.

Most chat tutorials flip it with `reverse: true`. Now older history loads cleanly above, because the list grows away from the bottom.

The catch is that **new messages and streaming tokens at the bottom push everything up**. If you are reading earlier text while a reply streams in, the page slides out from under your eyes. Fixing that by hand means fragile offset math that breaks again when an image loads and changes height.

`TurnScrollView` skips that trade-off by using Flutter's `Viewport(center:)`. Instead of measuring from either edge, **it measures from a message in the middle**. History can load above and replies can stream below without moving what you are reading.

That same center anchor is why `scrollTo(id)` can jump straight to any message in a 10,000+ item chat while only building about one screen of widgets.''',
  ),
  (
    label: 'How is this built?',
    prompt: 'How is this demo chat built with turns?',
    reply: '''
This demo runs on a single `TurnScrollView` with three key settings wired up:

```dart
TurnScrollView(
  pinnedId: latestPromptId,
  anchorConfig: TurnAnchorConfig(alignment: 0.2),
  followBottom: true,
  // messages and builder
)
```

When you tapped this prompt, its ID became `pinnedId`. That tells the scroll view to **rest your message 20% down from the top** via `TurnAnchorConfig(alignment: 0.2)` and reserve blank room below it for the incoming answer. As tokens stream in, your prompt stays locked in place instead of jumping around while the bubble grows.

While the reply still fits in the window, nothing scrolls at all. Once the text outgrows the screen, `followBottom: true` takes over and follows the newest lines downward.

**Try scrolling up right now while this is still typing.** The moment you drag away from the bottom, `followBottom` lets go so you can read earlier lines without fighting an auto-scroll loop. Scroll back to the bottom and it picks right back up.

For the text itself, each reply streams through `MarkdownSession`, which parses only the last block on each token instead of re-parsing the whole message from scratch. If you want the same setup in your Flutter app, run `flutter pub add turns`.''',
  ),
];
