import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:turns_example/src/demo/demo_copy.dart';

/// Today, at midnight.
DateTime get demoToday {
  final now = DateTime.now();
  return DateTime(now.year, now.month, now.day);
}

/// [day] moved by [days] calendar days.
DateTime addDays(DateTime day, int days) =>
    DateTime(day.year, day.month, day.day + days);

/// How a day header names [day]: "Today", "Yesterday", "Tue, Sep 8".
String dayLabel(DateTime day) {
  final today = demoToday;
  final days = today.difference(day).inDays;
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
  return day.year == today.year ? label : '$label, ${day.year}';
}

/// [minute] after midnight as "09:41".
String clockOf(int minute) =>
    '${(minute ~/ 60).toString().padLeft(2, '0')}:'
    '${(minute % 60).toString().padLeft(2, '0')}';

/// A message in the assistant chat.
@immutable
class AiMessage {
  const AiMessage({
    required this.id,
    required this.fromUser,
    required this.text,
    required this.day,
    required this.time,
    this.steps = const [],
    this.stepsDone = 0,
    this.streaming = false,
    this.action,
  });

  final String id;
  final bool fromUser;
  final String text;

  /// The day it was sent, at midnight: its section.
  final DateTime day;
  final String time;

  /// What the assistant looked at before answering.
  final List<DemoStep> steps;

  /// How many of [steps] are done.
  final int stepsDone;

  /// Whether [text] is still arriving.
  final bool streaming;

  /// The label of a button under the reply, once it is done.
  final String? action;

  AiMessage copyWith({String? text, int? stepsDone, bool? streaming}) =>
      AiMessage(
        id: id,
        fromUser: fromUser,
        text: text ?? this.text,
        day: day,
        time: time,
        steps: steps,
        stepsDone: stepsDone ?? this.stepsDone,
        streaming: streaming ?? this.streaming,
        action: action,
      );
}

/// Eight months of chat with the assistant, up to yesterday, generated the
/// same way every time.
abstract final class AssistantHistory {
  /// The id of the very first message.
  static const firstId = 'h0';

  static final List<AiMessage> messages = _generate();

  static List<AiMessage> _generate() {
    final random = math.Random(7);
    final today = demoToday;
    final start = today.subtract(const Duration(days: 243));
    final messages = <AiMessage>[];
    final recent = <int>[];

    int pick() {
      for (var tries = 0; tries < 20; tries++) {
        final i = random.nextInt(historyExchanges.length);
        if (!recent.contains(i)) {
          recent.add(i);
          if (recent.length > 14) recent.removeAt(0);
          return i;
        }
      }
      return random.nextInt(historyExchanges.length);
    }

    void add(DateTime day, int minute, String prompt, String reply) {
      final time = clockOf(minute);
      final n = messages.length;
      messages
        ..add(
          AiMessage(
            id: 'h$n',
            fromUser: true,
            text: prompt,
            day: day,
            time: time,
          ),
        )
        ..add(
          AiMessage(
            id: 'h${n + 1}',
            fromUser: false,
            text: reply,
            day: day,
            time: time,
          ),
        );
    }

    for (var day = start; day.isBefore(today); day = addDays(day, 1)) {
      final first = day == start;
      if (!first && random.nextDouble() < 0.14) continue;
      final perDay = first ? 1 : 3 + random.nextInt(14);
      var minute = 8 * 60 + random.nextInt(90);
      for (var i = 0; i < perDay; i++) {
        if (first) {
          add(day, minute, firstExchange.prompt, firstExchange.reply);
        } else {
          final (prompt, reply) = historyExchanges[pick()];
          add(day, minute, prompt, reply);
        }
        minute = math.min(23 * 60 + 50, minute + 4 + random.nextInt(70));
      }
    }
    return messages;
  }
}

/// A message in the team chat.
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
  final DateTime day;
  final int minute;
  final String text;

  /// The id of the message it replies to.
  final int? quotes;

  /// Emoji and how many reacted with it.
  final List<(String, int)> reactions;

  /// Whether it shows a preview of the link it sends.
  final bool unfurl;

  TeamMessage withReaction(String emoji) => TeamMessage(
    id: id,
    author: author,
    day: day,
    minute: minute,
    text: text,
    quotes: quotes,
    unfurl: unfurl,
    reactions: [
      for (final (e, n) in reactions)
        if (e == emoji) (e, n + 1) else (e, n),
      if (!reactions.any((r) => r.$1 == emoji)) (emoji, 1),
    ],
  );

  String get time => clockOf(minute);
}

/// A channel and its history, generated the same way every time.
class TeamChannel {
  TeamChannel._(this.copy, this.messages);

  factory TeamChannel.generate(ChannelCopy copy, int seed) =>
      TeamChannel._(copy, _generate(copy, seed));

  final ChannelCopy copy;

  final List<TeamMessage> messages;

  /// The id of [launchPlan] in #launch-day.
  static const planId = 140;

  /// The minute the history ends at today.
  static const lastMinute = 9 * 60 + 40;

  static final channels = [
    TeamChannel.generate(launchDayCopy, 11),
    TeamChannel.generate(designCopy, 12),
    TeamChannel.generate(randomCopy, 13),
  ];

  static List<TeamMessage> _generate(ChannelCopy copy, int seed) {
    final random = math.Random(seed);
    final count = copy.count;
    final launch = identical(copy, launchDayCopy);

    // Days and minutes, backwards from today, then in order.
    final stamps = <(DateTime, int)>[];
    var day = demoToday;
    var today = true;
    while (stamps.length < count) {
      final weekend = day.weekday >= DateTime.saturday;
      final perDay = today
          ? 26
          : weekend
          ? 1 + random.nextInt(8)
          : 24 + random.nextInt(40);
      final end = today ? lastMinute : 17 * 60 + random.nextInt(150);
      final begin = today ? 8 * 60 : 8 * 60 + random.nextInt(60);
      final minutes = [
        for (var i = 0; i < perDay; i++)
          begin + random.nextInt(math.max(1, end - begin)),
      ]..sort((a, b) => b - a);
      for (final minute in minutes) {
        if (stamps.length >= count) break;
        stamps.add((day, minute));
      }
      day = addDays(day, -1);
      today = false;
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
    const emoji = ['👍', '🎉', '🚀', '👀', '😂', '❤️', '✅', '🙏'];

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
      final reactions = <(String, int)>[];
      if (random.nextDouble() < 0.14) {
        final kinds = [...emoji]..shuffle(random);
        for (final kind in kinds.take(1 + random.nextInt(3))) {
          reactions.add((kind, 1 + random.nextInt(5)));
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
