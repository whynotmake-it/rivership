import 'package:flutter/widgets.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// What people react with.
enum ReactionKind {
  thumbsUp('Thumbs up', LucideIcons.thumbsUp),
  party('Party', LucideIcons.partyPopper),
  rocket('Rocket', LucideIcons.rocket),
  eyes('Looking', LucideIcons.eye),
  laugh('Laugh', LucideIcons.laugh),
  heart('Love', LucideIcons.heart),
  done('Done', LucideIcons.circleCheck),
  thanks('Thanks', LucideIcons.handHeart),
  target('Spot on', LucideIcons.target);

  const ReactionKind(this.label, this.icon);

  final String label;
  final IconData icon;
}

/// The Kite team, and you.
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

/// The message far back in #launch-day that a live message quotes, so
/// tapping the quote flies through thousands of messages.
const launchPlan = (
  author: Teammate.maya,
  text: 'Plan: launch in March. Sleep in April.',
);

/// The #launch-day messages that come in live, in order.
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

/// What you ask in #launch-day: whatever you type there first comes out as
/// this, a key at a time.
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
  const Reacts(super.after, this.kind);

  final ReactionKind kind;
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
  Reacts(Duration(milliseconds: 220), ReactionKind.target),
  Answers(
    Duration(milliseconds: 380),
    Teammate.sam,
    "turns. You've been using it all morning.",
  ),
  Reacts(Duration(milliseconds: 180), ReactionKind.target),
  Answers(
    Duration(milliseconds: 420),
    Teammate.priya,
    "turns! The one where the scroll doesn't jump.",
  ),
  Reacts(Duration(milliseconds: 160), ReactionKind.target),
  Answers(Duration(milliseconds: 460), Teammate.theo, "It's always turns."),
  Reacts(Duration(milliseconds: 200), ReactionKind.target),
];
