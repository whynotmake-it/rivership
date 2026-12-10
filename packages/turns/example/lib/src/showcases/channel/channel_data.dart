import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:turns_example/src/showcases/channel/channel_copy.dart';

/// Today, at midnight.
DateTime get today {
  final now = DateTime.now();
  return DateTime(now.year, now.month, now.day);
}

/// [day] moved by [days] calendar days.
DateTime addDays(DateTime day, int days) =>
    DateTime(day.year, day.month, day.day + days);

/// How a day header names [day]: "Today", "Yesterday", "Tue, Sep 8".
String dayLabel(DateTime day) {
  final now = today;
  final days = now.difference(day).inDays;
  if (days == 0) return 'Today';
  if (days == 1) return 'Yesterday';
  const weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
  const months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];
  final label =
      '${weekdays[day.weekday - 1]}, ${months[day.month - 1]} ${day.day}';
  return day.year == now.year ? label : '$label, ${day.year}';
}

/// [minute] after midnight as "09:41".
String clockOf(int minute) =>
    '${(minute ~/ 60).toString().padLeft(2, '0')}:'
    '${(minute % 60).toString().padLeft(2, '0')}';

/// A reaction under a message, and how many reacted with it.
@immutable
class Reaction {
  const Reaction({required this.kind, required this.count, this.mine = false});

  final ReactionKind kind;
  final int count;

  /// Whether you reacted.
  final bool mine;

  /// This reaction after you tap it.
  Reaction toggled() =>
      Reaction(kind: kind, count: count + (mine ? -1 : 1), mine: !mine);
}

/// A message in a Kite channel.
@immutable
class TeamMessage {
  const TeamMessage({
    required this.id,
    required this.author,
    required this.day,
    required this.minute,
    required this.text,
    this.quotes,
    this.reactions = const [],
    this.unfurl = false,
  });

  /// Its place in the channel, also its identity.
  final int id;
  final Teammate author;

  /// The day it was sent, at midnight: its section.
  final DateTime day;

  /// Minutes after midnight it was sent.
  final int minute;
  final String text;

  /// The id of the message it replies to.
  final int? quotes;

  final List<Reaction> reactions;

  /// Whether it shows a preview of the link it sends.
  final bool unfurl;

  /// This message with [reactions] in place of its own.
  TeamMessage withReactions(List<Reaction> reactions) => TeamMessage(
    id: id,
    author: author,
    day: day,
    minute: minute,
    text: text,
    quotes: quotes,
    unfurl: unfurl,
    reactions: reactions,
  );

  /// This message with one more [kind].
  TeamMessage withReaction(ReactionKind kind) => withReactions([
    for (final reaction in reactions)
      if (reaction.kind == kind)
        Reaction(kind: kind, count: reaction.count + 1, mine: reaction.mine)
      else
        reaction,
    if (!reactions.any((r) => r.kind == kind)) Reaction(kind: kind, count: 1),
  ]);

  String get time => clockOf(minute);
}

/// A channel and its history, generated the same way every time.
class TeamChannel {
  TeamChannel._(this.copy, this.messages);

  factory TeamChannel._generated(ChannelCopy copy, int seed) =>
      TeamChannel._(copy, _generate(copy, seed));

  final ChannelCopy copy;

  /// The history, oldest first. A message's id is its index.
  final List<TeamMessage> messages;

  int get count => messages.length;

  /// The id of [launchPlan] in #launch-day.
  static const planId = 140;

  /// The minute the history ends at today.
  static const lastMinute = 9 * 60 + 40;

  /// How many messages at the end of #launch-day you have not read.
  static const unread = 15;

  static final channels = [
    TeamChannel._generated(launchDayCopy, 11),
    TeamChannel._generated(designCopy, 12),
    TeamChannel._generated(randomCopy, 13),
  ];

  /// #launch-day, the channel the showcase opens.
  static TeamChannel get launchDay => channels.first;

  /// The first message you have not read.
  int get firstUnread => count - unread;

  /// The message a link opened the channel at: one of Theo's, a little past
  /// the middle of the history.
  late final int linked = messages
      .firstWhere((m) => m.id >= count * 0.55 && m.author == Teammate.theo)
      .id;

  static List<TeamMessage> _generate(ChannelCopy copy, int seed) {
    final random = math.Random(seed);
    final count = copy.count;
    final launch = identical(copy, launchDayCopy);

    // Days and minutes, backwards from today, then in order.
    final stamps = <(DateTime, int)>[];
    var day = today;
    var isToday = true;
    while (stamps.length < count) {
      final weekend = day.weekday >= DateTime.saturday;
      final perDay = isToday
          ? 26
          : weekend
          ? 1 + random.nextInt(8)
          : 24 + random.nextInt(40);
      final end = isToday ? lastMinute : 17 * 60 + random.nextInt(150);
      final begin = isToday ? 8 * 60 : 8 * 60 + random.nextInt(60);
      final minutes = [
        for (var i = 0; i < perDay; i++)
          begin + random.nextInt(math.max(1, end - begin)),
      ]..sort((a, b) => b - a);
      for (final minute in minutes) {
        if (stamps.length >= count) break;
        stamps.add((day, minute));
      }
      day = addDays(day, -1);
      isToday = false;
    }
    final ordered = stamps.reversed.toList();

    const weights = {
      Teammate.maya: 20,
      Teammate.devon: 22,
      Teammate.priya: 18,
      Teammate.sam: 16,
      Teammate.theo: 16,
      Teammate.you: 8,
    };
    final authors = [
      for (final MapEntry(:key, :value) in weights.entries)
        if (copy.lines.containsKey(key))
          for (var i = 0; i < value; i++) key,
    ];

    final messages = <TeamMessage>[];
    final recent = <String>[];
    String line(Teammate author) {
      final pool = copy.lines[author]!;
      for (var tries = 0; tries < 10; tries++) {
        final text = pool[random.nextInt(pool.length)];
        if (!recent.contains(text)) {
          recent.add(text);
          if (recent.length > 12) recent.removeAt(0);
          return text;
        }
      }
      return pool[random.nextInt(pool.length)];
    }

    for (var id = 0; id < count; id++) {
      final (day, minute) = ordered[id];
      var author = authors[random.nextInt(authors.length)];
      String text;
      int? quotes;
      if (launch && id == planId) {
        author = launchPlan.author;
        text = launchPlan.text;
      } else if (id > 40 && random.nextDouble() < 0.04) {
        quotes = id - 3 - random.nextInt(math.min(id - 3, 1500));
        text = quoteReplies[random.nextInt(quoteReplies.length)];
      } else {
        text = line(author);
      }
      final reactions = <Reaction>[];
      if (random.nextDouble() < 0.14) {
        final kinds = [
          for (final kind in ReactionKind.values)
            if (kind != ReactionKind.target) kind,
        ]..shuffle(random);
        for (final kind in kinds.take(1 + random.nextInt(3))) {
          reactions.add(Reaction(kind: kind, count: 1 + random.nextInt(5)));
        }
      }
      messages.add(
        TeamMessage(
          id: id,
          author: author,
          day: day,
          minute: minute,
          text: text,
          quotes: quotes,
          reactions: reactions,
        ),
      );
    }
    return messages;
  }
}
