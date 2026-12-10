// Every word the launch demo shows: the three prompts the presenter types,
// the assistant's scripted replies, and the lines the two histories are
// generated from.

import 'package:flutter/widgets.dart';

const _firstPrompt =
    "Everybody is building AI chat UI now, what's the best package for "
    'Flutter?';

/// The prompts the presenter ghost-types, in order.
const demoPrompts = [
  _firstPrompt,
  "Fine, I'll just have my agent build one.",
  'Sounds like a great package for AI chats!',
];

/// Where the link in the second reply goes: the first message of the chat.
const firstMessageLink = 'turn://first';

/// A thinking step the assistant shows before it answers.
@immutable
class DemoStep {
  const DemoStep(this.title, this.done, this.detail);

  /// What it says while it runs, such as "Searching packages".
  final String title;

  /// What it says once done, such as "Searched packages".
  final String done;
  final String detail;
}

/// How fast a part of a reply streams.
enum StreamPace {
  /// About as fast as a model writes a short answer: a word at a time.
  normal(1, Duration(milliseconds: 42), Duration(milliseconds: 30)),

  /// Faster than anyone reads, still a few words at a time.
  fast(3, Duration(milliseconds: 16), Duration.zero);

  const StreamPace(this.words, this.tick, this.jitter);

  /// Words per tick.
  final int words;
  final Duration tick;

  /// Up to this much longer, at random, per tick, so it doesn't tick like a
  /// metronome.
  final Duration jitter;
}

/// A part of a scripted reply: text that streams, or a pause.
sealed class ReplyPart {
  const ReplyPart();
}

final class StreamPart extends ReplyPart {
  const StreamPart(this.text, {this.pace = StreamPace.normal});

  /// The markdown. `{count}` becomes the number of messages above the
  /// reply.
  final String text;
  final StreamPace pace;
}

final class PausePart extends ReplyPart {
  const PausePart(this.duration);

  final Duration duration;
}

/// A scripted reply.
@immutable
class DemoReply {
  const DemoReply({
    required this.parts,
    this.steps = const [],
    this.action,
  });

  final List<DemoStep> steps;
  final List<ReplyPart> parts;

  /// The label of a button under the finished reply.
  final String? action;
}

/// The replies to [demoPrompts], in the same order.
const demoReplies = [
  DemoReply(
    steps: [
      DemoStep(
        'Searching packages',
        'Searched packages',
        'chat ui · chat bubbles · llm chat',
      ),
      DemoStep(
        'Reading open issues',
        'Read open issues',
        'scroll jumps · keyboard · streaming',
      ),
      DemoStep(
        'Checking scroll behaviour',
        'Checked scroll behaviour',
        'loading history · jumping to a message',
      ),
    ],
    parts: [
      PausePart(Duration(milliseconds: 350)),
      StreamPart("Honestly? There isn't a great one yet."),
      PausePart(Duration(milliseconds: 600)),
      StreamPart(
        '\n\nYou can grab a prebuilt chat kit and fight its opinions, or '
        'build your own and fight scroll position for a month.',
      ),
    ],
  ),
  DemoReply(
    parts: [
      PausePart(Duration(milliseconds: 500)),
      StreamPart("Sure. It'll look done by lunch."),
      PausePart(Duration(milliseconds: 1700)),
      StreamPart('\n\nThen it meets these:'),
      PausePart(Duration(milliseconds: 450)),
      StreamPart(
        '''

### Scrolling
- Loading older messages shoves what you're reading off screen.
- Opening a chat at an old message means building everything after it first.
- Jumping 5,000 messages back takes a frozen second and lands in the wrong place.
- An image loads above you and your place is gone.
- The scrollbar thumb jumps around as rows get measured.''',
        pace: StreamPace.fast,
      ),
      PausePart(Duration(milliseconds: 380)),
      StreamPart('''

### Streaming
- The question scrolls away while the answer streams in.
- Auto-scroll fights you when you try to scroll up mid-reply.
- Half-finished `**bold**` and code fences flash as raw symbols.
- Every new token parses the whole reply again.''', pace: StreamPace.fast),
      PausePart(Duration(milliseconds: 380)),
      StreamPart('''

### Everything else
- The keyboard opens and the last message jumps.
- Sticky day headers overlap instead of pushing each other out.
- Reduced motion still slides everything around.''', pace: StreamPace.fast),
      PausePart(Duration(milliseconds: 900)),
      StreamPart(
        '\n\nThat finished streaming before you got past the first heading.',
      ),
      PausePart(Duration(milliseconds: 1100)),
      StreamPart('\n\nAnyway, this chat handles all of them.'),
      PausePart(Duration(milliseconds: 1300)),
      StreamPart(
        "\n\nRemember the first thing you ever asked me? It's {count} "
        'messages up. [Take me there]($firstMessageLink)',
      ),
    ],
  ),
  DemoReply(
    parts: [
      PausePart(Duration(milliseconds: 500)),
      StreamPart("It's better than that."),
      PausePart(Duration(milliseconds: 800)),
      StreamPart(
        '\n\nThink about chat from first principles and the same primitives '
        'build any chat UI.',
      ),
    ],
    action: 'Try a busier room',
  ),
];

/// The very first exchange of the chat, eight months ago.
const firstExchange = (
  prompt: 'Why does my chat list jump every time I load older messages?',
  reply:
      'Because it measures from the top, so everything you add above pushes '
      "the rest down. It's a classic.",
);

/// The exchanges eight months of chat are drawn from.
const historyExchanges = <(String, String)>[
  (
    'Can you make this sound less passive-aggressive? "As per my last email, '
        'the deadline was Friday."',
    'Try: "Just a quick reminder that we were aiming for Friday. Is that '
        'still realistic on your side?"',
  ),
  (
    "What's a good name for a widget that shows a list of avatars "
        'overlapping each other?',
    '- **AvatarStack**: says exactly what it is.\n'
        '- **FacePile**: the name most design systems use.\n'
        '- **AvatarGroup**: neutral, if it may not always overlap.\n\n'
        "I'd go with **AvatarStack**.",
  ),
  (
    'Why does `setState` not rebuild my child widget?',
    'Usually because the child is `const` or cached in a field, so Flutter '
        'sees the same instance and skips it. Pass the new value down as a '
        'constructor argument instead of reading it once in `initState`.',
  ),
  (
    'How long should I boil an egg for a jammy yolk?',
    'Six and a half minutes from boiling, then straight into ice water for '
        'two. Fridge-cold eggs need about 30 seconds more.',
  ),
  (
    'Quick sanity check: is `Duration(milliseconds: 1500)` the same as '
        '1.5 seconds?',
    'Yes. `Duration(milliseconds: 1500).inMilliseconds / 1000` is `1.5`.',
  ),
  (
    'Write a commit message for: fixed the scroll jumping when the keyboard '
        'opens',
    '```\nfix(chat): keep the last message in place when the keyboard opens\n'
        '```',
  ),
  (
    "What's the difference between `Expanded` and `Flexible`?",
    '`Expanded` forces its child to fill the space it gets. `Flexible` lets '
        'the child be smaller. `Expanded` is just `Flexible(fit: '
        'FlexFit.tight)`.',
  ),
  (
    'Suggest three titles for a talk about building chat apps',
    '1. **Scroll Position Is a Lie**\n'
        '2. **Bottom-Up: Rethinking the Chat List**\n'
        '3. **Every Message Is a Turn**',
  ),
  (
    'Is it weird to drink coffee after 4pm?',
    "Not weird, but caffeine's half-life is about five hours. A 4pm coffee "
        'is still half there at 9pm.',
  ),
  (
    'How do I debounce a text field in Flutter without a package?',
    '```dart\nTimer? _debounce;\n\nvoid _onChanged(String value) {\n'
        '  _debounce?.cancel();\n'
        '  _debounce = Timer(const Duration(milliseconds: 300), () {\n'
        '    search(value);\n  });\n}\n```\n\n'
        'Cancel `_debounce` in `dispose` too.',
  ),
  (
    'Explain springs vs curves for animation in one paragraph',
    'A curve has a fixed duration and a fixed shape, so it has to restart '
        'when the target changes. A spring only knows where it is, how fast '
        'it moves and where it wants to go, so it can change course mid-way '
        'and keep its momentum. That is why springs feel physical when you '
        'interrupt them.',
  ),
  (
    'What should I cook tonight with leeks, potatoes and not much else?',
    'Leek and potato soup. Soften the leeks in butter for ten minutes, add '
        'potatoes and stock, simmer twenty minutes, blend, salt. Done.',
  ),
  (
    'Can you review this name: `ChatListScrollPositionManagerController`?',
    "It's doing a lot of work. If it controls a chat list's scrolling, "
        '`ChatScrollController` says the same thing in half the words.',
  ),
  (
    'How many messages does a typical support chat have?',
    'Most resolve in 10 to 30 messages. Long-running team channels are a '
        'different story: tens of thousands is normal.',
  ),
  (
    "Why is my `ListView` with `reverse: true` showing items in the wrong "
        'order?',
    'With `reverse: true`, index 0 sits at the bottom. Keep your list '
        'newest-first, or reverse the index in the builder: '
        '`items[items.length - 1 - index]`.',
  ),
  (
    'Help me say no to a meeting politely',
    '"Thanks for including me. I don\'t think I can add much here, so I\'ll '
        'skip this one. Happy to look at the notes afterwards."',
  ),
  (
    'What does `RenderSliver` actually do?',
    'It lays out a piece of a scroll view. Given how far the view has '
        'scrolled and how much room is left, it reports how much it paints '
        'and how much it takes up, so slivers can share one viewport lazily.',
  ),
  (
    'Plan a 3 day trip to Lisbon',
    '**Day 1:** Alfama and the castle, dinner in Mouraria.\n\n'
        '**Day 2:** Belém in the morning, LX Factory in the afternoon.\n\n'
        '**Day 3:** Day trip to Sintra, back for sunset at a miradouro.',
  ),
  (
    'Is 120 ms too slow for a button press animation?',
    'For the press itself, yes, a little. Aim for the press to show within '
        'one frame and settle in about 100 ms. The release can take longer.',
  ),
  (
    'Shorten: "We are currently in the process of looking into the issue"',
    '"We\'re looking into it."',
  ),
  (
    'How do I keep a widget state alive when it scrolls off screen?',
    'Mix `AutomaticKeepAliveClientMixin` into its `State`, return `true` from '
        '`wantKeepAlive`, and call `super.build(context)`.',
  ),
  (
    'Give me a regex for a hex color like #1A2B3C',
    '```\n^#(?:[0-9a-fA-F]{3}){1,2}\$\n```\n\nIt matches both `#abc` and '
        '`#aabbcc`.',
  ),
  (
    "What's a good way to test scroll behaviour in widget tests?",
    'Drive it like a user: `tester.drag` or `tester.fling` on the list, '
        '`pumpAndSettle`, then assert what is on screen with '
        '`tester.getRect` on the widgets you care about.',
  ),
  (
    'My plant has yellow leaves at the bottom, should I worry?',
    'Lower leaves yellowing one at a time is usually just age. Lots at once, '
        'or soggy soil, means overwatering. Let it dry out between waterings.',
  ),
  (
    'Can markdown tables stream nicely?',
    'They can, if the parser treats a half-received row as a row and not as '
        'a paragraph. Otherwise the table flickers between text and grid as '
        'each pipe arrives.',
  ),
  (
    'Rewrite this error: "Error 500: Unexpected null value"',
    '"Something went wrong on our side. Try again, and if it keeps '
        'happening, let us know."',
  ),
  (
    'How do I make a pill-shaped button?',
    'Give it a fully rounded shape: `RoundedSuperellipseBorder(borderRadius: '
        'BorderRadius.circular(999))`. Any radius larger than half the height '
        'works.',
  ),
  (
    'What happened in the 1969 moon landing in two sentences?',
    'Apollo 11 landed Neil Armstrong and Buzz Aldrin on the Moon on July '
        '20, 1969, while Michael Collins orbited above. They spent about two '
        'and a half hours outside and came home safely four days later.',
  ),
  (
    'Why does my app jank on the first frame of a page transition?',
    'Usually shader compilation or a heavy first build. Profile in profile '
        'mode, look for a long build or raster frame, and move expensive work '
        'out of `build`.',
  ),
  (
    'Make this tweet better: "we shipped dark mode"',
    '"Dark mode is here. Your eyes at 2am will thank you."',
  ),
  (
    "What's the best way to store a draft message while the user switches "
        'chats?',
    'Keep one `TextEditingController` per chat in a map keyed by chat id, '
        'and dispose them when the chat is deleted. Persist to disk only if '
        'drafts should survive a restart.',
  ),
  (
    'Does `Future.wait` run things in parallel?',
    'It runs them concurrently: all futures start right away and it '
        'completes when the last one does. On one isolate, that is not '
        'parallel CPU work.',
  ),
  (
    'How do I center a title in a Row with a back button on the left?',
    'Put the title in a `Stack` instead: the back button aligned left, the '
        'title `Center`ed across the full width. In a `Row`, the button '
        'pushes the centre over.',
  ),
  (
    "Thanks, that worked!",
    'Glad to hear it.',
  ),
  (
    'Name ideas for a coffee subscription',
    '- **Daily Grind**\n- **Second Cup**\n- **Bean There**\n'
        '- **Pour Decisions**',
  ),
  (
    "What's a sensible default spacing scale?",
    '4, 8, 12, 16, 24, 32, 48, 64. Small steps where elements sit close, '
        'bigger jumps between sections.',
  ),
];

/// People in the team chat.
enum Teammate {
  maya('Maya Chen', 'MC', 330),
  devon('Devon Price', 'DP', 28),
  priya('Priya Nair', 'PN', 150),
  sam('Sam Okafor', 'SO', 210),
  theo('Theo Laurent', 'TL', 262),
  you('You', 'YO', 190);

  const Teammate(this.name, this.initials, this.hue);

  final String name;
  final String initials;

  /// The hue of the person's avatar and quote bar.
  final double hue;

  String get firstName => name.split(' ').first;
}

/// A channel in the team chat and the lines its history is made of.
@immutable
class ChannelCopy {
  const ChannelCopy({
    required this.name,
    required this.topic,
    required this.count,
    required this.lines,
  });

  final String name;
  final String topic;

  /// How many messages its history has.
  final int count;

  final Map<Teammate, List<String>> lines;
}

const launchDayCopy = ChannelCopy(
  name: 'launch-day',
  topic: 'Ship it. Then sleep.',
  count: 6200,
  lines: {
    Teammate.maya: [
      'Standup in five, keep it short today.',
      'Moving the beta invite batch to tomorrow morning.',
      'Can everyone update their tickets before the planning call?',
      'Roadmap doc is updated, comments welcome.',
      'We are cutting the export feature from v1. It comes back in v1.1.',
      "Reminder: freeze is Thursday. Nothing new after that, I mean it.",
      'Beta feedback summary is in the shared folder.',
      'Who owns the onboarding emails?',
    ],
    Teammate.devon: [
      'Pushed a fix for the flaky login test.',
      'Staging is down for ten minutes, migrating the database.',
      'PR is up for the new settings page, small one.',
      'Found the memory leak. It was the image cache, as always.',
      'Bumped the minimum iOS version, heads up.',
      'CI is green again.',
      'Anyone else seeing slow builds today?',
      'Rolled back the last deploy, investigating.',
    ],
    Teammate.priya: [
      'Accessibility pass on the checkout flow is done.',
      'Dark mode contrast issues fixed on the dashboard.',
      'I can take the keyboard shortcuts ticket.',
      'Scroll jank on Android is gone with the new list.',
      "Reviewed Devon's PR, two small comments.",
      'Wrote tests for the sync engine edge cases.',
      'Release notes draft is in the doc.',
      'Crash rate is down to 0.02% this week.',
    ],
    Teammate.sam: [
      'Landing page copy v3 is ready for review.',
      'Press kit is done, screenshots need a refresh though.',
      'Newsletter goes out Tuesday, any last features to mention?',
      'Booked the launch slot for 9am Pacific.',
      'Can I get a short demo video by Friday?',
      'Waitlist is at 4,200. People want this.',
      'Social posts are scheduled.',
      'Who wants to do the podcast interview?',
    ],
    Teammate.theo: [
      'New icon set is in Figma.',
      'Tweaked the empty states, much friendlier now.',
      'Spacing on the settings page is off by 4px, fixing.',
      'Loading skeletons are in.',
      'I made the onboarding illustrations less sad.',
      'Brand colors are final. Finally.',
      'Prototype for the share sheet is up.',
      'Can we talk about the button radius again.',
    ],
    Teammate.you: [
      'Looks good to me.',
      'On it.',
      'Merged.',
      'Can someone review my PR when they have a minute?',
      'Taking lunch, back in 30.',
      'Nice work everyone.',
    ],
  },
);

const designCopy = ChannelCopy(
  name: 'design-nitpicks',
  topic: 'Pixels matter.',
  count: 2400,
  lines: {
    Teammate.theo: [
      'That shadow is doing too much.',
      'Can we align these to the baseline grid?',
      'The icon is 1px off center. I cannot unsee it.',
      'Too many font weights on this screen.',
      'Updated the spacing tokens.',
    ],
    Teammate.priya: [
      'Focus ring is invisible on the brand color.',
      'This needs a hover state.',
      'Contrast ratio is 3.9, needs to be 4.5.',
    ],
    Teammate.maya: [
      'Users will not notice. I noticed.',
      'Ship it, polish in the next pass.',
    ],
    Teammate.devon: [
      'Is that a superellipse or a rounded rect?',
      'Implemented, let me know if it looks right.',
    ],
    Teammate.sam: ['Which screenshot should go on the homepage?'],
    Teammate.you: ['Agreed.', 'Fixed in the latest build.'],
  },
);

const randomCopy = ChannelCopy(
  name: 'random',
  topic: 'Everything else.',
  count: 3100,
  lines: {
    Teammate.sam: [
      'Who took the last oat milk.',
      'Lunch order going in, reply with your pick.',
      'Friday drinks still on?',
    ],
    Teammate.devon: [
      'My cat just merged a PR. Kidding. Mostly.',
      'Coffee machine is fixed!',
      'Anyone watching the game tonight?',
    ],
    Teammate.theo: [
      'Look at this sunset from the office.',
      'Found a great typeface, sharing in #design-nitpicks.',
    ],
    Teammate.priya: [
      'Book club pick for next month?',
      'Running 10 minutes late, train is stuck.',
    ],
    Teammate.maya: [
      'Office is closed Monday, enjoy the long weekend.',
      'Cake in the kitchen!',
    ],
    Teammate.you: ['Ha.', 'Count me in.'],
  },
);

/// Lines that reply to an earlier message.
const quoteReplies = [
  'Bringing this back up.',
  'Did we ever decide on this?',
  'This aged well.',
  'Following up on this one.',
  'Still true, by the way.',
  'Adding this to the launch checklist.',
];

/// The message planted far back in #launch-day that a live message later
/// quotes.
const launchPlan = (
  author: Teammate.maya,
  text: 'Plan: launch in March. Sleep in April.',
);

/// The launch-day messages that come in live, in order, after the switch.
const launchLive = <(Teammate, String)>[
  (Teammate.maya, 'Release build is green. Deep breaths everyone.'),
  (
    Teammate.devon,
    'Did someone double-check the landing page on narrow screens?',
  ),
  (
    Teammate.priya,
    'Checked it ten minutes ago. One button wrapped, already patched.',
  ),
  (
    Teammate.sam,
    'Blog post is queued. Please tell me nobody found a typo in the headline.',
  ),
  (Teammate.theo, "Too late, I'm reading it now."),
  (Teammate.sam, 'Theo please.'),
  (Teammate.theo, "It's clean. Carry on."),
  (Teammate.maya, 'Waitlist emails going out in five.'),
  (Teammate.devon, 'Traffic graph just woke up.'),
  (
    Teammate.priya,
    'Someone in the comments already asked if it supports dark mode.',
  ),
  (Teammate.maya, 'It literally opened in dark mode.'),
  (Teammate.sam, "We're officially launched."),
];

/// What keeps coming in after [launchLive]. The first one quotes
/// [launchPlan].
const launchAfter = <(Teammate, String)>[
  (Teammate.theo, 'Found the original plan. We were only a little late.'),
  (Teammate.devon, 'Signups just passed 1,000.'),
  (Teammate.priya, 'Support inbox is calm. Suspiciously calm.'),
  (Teammate.sam, 'We are on the front page!'),
  (Teammate.maya, 'Proud of this team.'),
  (Teammate.devon, 'Servers are fine. I checked twice.'),
  (
    Teammate.theo,
    'Someone shared a screenshot of the empty state. My life is complete.',
  ),
  (Teammate.priya, 'First feature request is in. It is dark mode. Again.'),
  (Teammate.sam, 'Podcast booked for Thursday.'),
  (Teammate.maya, 'Cake is on its way to the office.'),
  (Teammate.devon, 'Error rate flat. Going to get a coffee.'),
  (Teammate.theo, 'Updated the press screenshots.'),
];

/// What you ask the team at the end; the presenter ghost-types it into the
/// team chat's composer.
const teamQuestion =
    "Hey guys, what's that chat package for Flutter called again?";

/// The link everybody sends.
const turnsLink = 'pub.dev/packages/turns';

/// A step of the team's answer to [teamQuestion]: who starts typing, who
/// sends what, and who piles a reaction onto the first answer.
sealed class AnswerBeat {
  const AnswerBeat(this.after);

  /// How long after the previous beat.
  final Duration after;
}

final class StartsTyping extends AnswerBeat {
  const StartsTyping(super.after, this.people);

  final List<Teammate> people;
}

final class Answers extends AnswerBeat {
  const Answers(super.after, this.person, this.text, {this.unfurl = false});

  final Teammate person;
  final String text;

  /// Whether the message shows a preview of [turnsLink].
  final bool unfurl;
}

final class Reacts extends AnswerBeat {
  const Reacts(super.after, this.emoji);

  final String emoji;
}

/// Everybody answers at once.
const teamAnswer = <AnswerBeat>[
  StartsTyping(Duration(milliseconds: 450), [
    Teammate.maya,
    Teammate.devon,
    Teammate.sam,
  ]),
  Answers(Duration(milliseconds: 650), Teammate.maya, 'turns'),
  StartsTyping(Duration(milliseconds: 150), [Teammate.priya, Teammate.theo]),
  Answers(
    Duration(milliseconds: 420),
    Teammate.devon,
    'turns $turnsLink',
    unfurl: true,
  ),
  Reacts(Duration(milliseconds: 220), '🎯'),
  Answers(
    Duration(milliseconds: 380),
    Teammate.sam,
    "turns. You've been using it all morning.",
  ),
  Reacts(Duration(milliseconds: 180), '🎯'),
  Answers(
    Duration(milliseconds: 420),
    Teammate.priya,
    "turns! The one where the scroll doesn't jump.",
  ),
  Reacts(Duration(milliseconds: 160), '🎯'),
  Answers(Duration(milliseconds: 460), Teammate.theo, "It's always turns."),
  Reacts(Duration(milliseconds: 200), '🎯'),
];

/// How long the answers stay on screen before the finale.
const finaleAfterAnswers = Duration(milliseconds: 1800);
