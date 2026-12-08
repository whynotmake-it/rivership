import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:turns_example/src/showcases/channel/channel_copy.dart';

/// The night crew of the Cerro Alto Observatory, and you.
enum Person {
  ines('Ines Duarte', 'ID', 210),
  kofi('Kofi Mensah', 'KM', 28),
  mei('Mei Tanaka', 'MT', 330),
  tomasz('Tomasz Wójcik', 'TW', 140),
  ravi('Ravi Iyer', 'RI', 262),
  you('You', 'YO', 185);

  const Person(this.name, this.initials, this.hue);

  final String name;
  final String initials;

  /// The hue of the person's avatar and quote bar.
  final double hue;
}

enum ReactionKind {
  thumbsUp('Thumbs up', LucideIcons.thumbsUp),
  check('Done', LucideIcons.check),
  eyes('Looking', LucideIcons.eye),
  star('Star', LucideIcons.star),
  moon('Good night', LucideIcons.moon);

  const ReactionKind(this.label, this.icon);

  final String label;
  final IconData icon;
}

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

/// Something under a message's text.
sealed class Attachment {
  const Attachment();
}

/// A photo of the sky or the instrument, painted from [seed].
final class PhotoAttachment extends Attachment {
  const PhotoAttachment({
    required this.seed,
    required this.caption,
    required this.aspect,
  });

  final int seed;
  final String caption;
  final double aspect;
}

final class FileAttachment extends Attachment {
  const FileAttachment({required this.name, required this.size});

  final String name;
  final String size;
}

/// One message in #night-shift.
@immutable
class ChannelMessage {
  const ChannelMessage({
    required this.id,
    required this.author,
    required this.day,
    required this.minute,
    required this.text,
    required this.dayLabel,
    this.quotes,
    this.attachment,
    this.reactions = const [],
  });

  /// Its place in the channel's history, also its identity.
  final int id;
  final Person author;

  /// The day it was sent, at midnight: its section.
  final DateTime day;

  /// Minutes after midnight it was sent.
  final int minute;
  final String text;

  /// The day as its header says it: "Today", "Yesterday", "Tue, Sep 8".
  final String dayLabel;

  /// The id of the message it replies to.
  final int? quotes;
  final Attachment? attachment;
  final List<Reaction> reactions;

  String get time =>
      '${(minute ~/ 60).toString().padLeft(2, '0')}:'
      '${(minute % 60).toString().padLeft(2, '0')}';
}

/// Five months of #night-shift, generated the same way every time.
class ChannelHistory {
  ChannelHistory._(this.messages);

  /// How many messages the channel has.
  static const count = 5000;

  /// How many at the end you have not read.
  static const unread = 15;

  static final instance = ChannelHistory._(_generate());

  final List<ChannelMessage> messages;

  /// The first message you have not read.
  int get firstUnread => count - unread;

  /// The message a link opened the channel at: a photo Ravi posted, a
  /// little past the middle of the history.
  late final int linked = messages
      .firstWhere(
        (m) =>
            m.id >= 2600 &&
            m.author == Person.ravi &&
            m.attachment is PhotoAttachment,
      )
      .id;

  /// The label for [day], relative to the last day of the history.
  String dayLabel(DateTime day) => _dayLabel(day, messages.last.day);

  static String _dayLabel(DateTime day, DateTime today) {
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
    return '${weekdays[day.weekday - 1]}, ${months[day.month - 1]} '
        '${day.day}';
  }

  static List<ChannelMessage> _generate() {
    final random = math.Random(42);
    T pick<T>(List<T> items) => items[random.nextInt(items.length)];

    // Days and times first, so the last day is known to be "Today".
    final stamps = <(DateTime, int, int)>[]; // day, minute, night
    var day = DateTime(2026, 7, 13);
    var night = 1;
    while (stamps.length < count) {
      final weekend = day.weekday >= DateTime.saturday;
      final perDay = weekend ? 6 + random.nextInt(14) : 18 + random.nextInt(34);
      var minute = 17 * 60 + random.nextInt(40);
      final span = (23 * 60 + 50) - minute;
      for (var i = 0; i < perDay && stamps.length < count; i++) {
        stamps.add((day, minute, night));
        final gap = span / perDay * (0.3 + random.nextDouble() * 1.4);
        minute = math.min(23 * 60 + 59, minute + math.max(1, gap.round()));
      }
      day = day.add(const Duration(days: 1));
      night++;
    }
    final today = stamps.last.$1;

    final recent = <String>[];
    String fill(String template, int minute, int night) {
      String clock() {
        final at = (minute + 10 + random.nextInt(180)) % (24 * 60);
        return '${(at ~/ 60).toString().padLeft(2, '0')}:'
            '${(at % 60).toString().padLeft(2, '0')}';
      }

      return template.replaceAllMapped(RegExp(r'\{(\w+)\}'), (match) {
        return switch (match[1]) {
          'target' => pick(_targets),
          'filter' => pick(_filters),
          'hum' => '${8 + random.nextInt(38)}',
          'wind' => '${5 + random.nextInt(44)}',
          'seeing' => (0.55 + random.nextInt(11) / 10).toStringAsFixed(1),
          'temp' => '${random.nextInt(14) - 4}',
          'n' => '$night',
          'frames' => '${12 + random.nextInt(229)}',
          'bad' => '${1 + random.nextInt(9)}',
          'time' => clock(),
          _ => match[0]!,
        };
      });
    }

    String fresh(List<String> templates) {
      // Never the same line as one of the last few messages.
      for (var tries = 0; tries < 12; tries++) {
        final template = pick(templates);
        if (!recent.contains(template)) {
          recent.add(template);
          if (recent.length > 24) recent.removeAt(0);
          return template;
        }
      }
      return pick(templates);
    }

    const weights = {
      Person.ines: 22,
      Person.kofi: 18,
      Person.mei: 16,
      Person.tomasz: 13,
      Person.ravi: 20,
      Person.you: 9,
    };
    final totalWeight = weights.values.reduce((a, b) => a + b);
    Person author() {
      var roll = random.nextInt(totalWeight);
      for (final MapEntry(:key, :value) in weights.entries) {
        if ((roll -= value) < 0) return key;
      }
      return Person.ines;
    }

    final messages = <ChannelMessage>[];
    for (var id = 0; id < count; id++) {
      final (day, minute, night) = stamps[id];
      final person = author();
      final roll = random.nextDouble();
      int? quotes;
      String template;
      if (id > 40 && roll < 0.05) {
        final reach = 3 + random.nextInt(math.min(id - 3, 1500));
        quotes = id - reach;
        template = fresh(_quoteReplies);
      } else if (person != Person.you && roll < 0.1) {
        template = fresh(
          longLines[person.name.split(' ').first.toLowerCase()]!,
        );
      } else if (person == Person.you || roll < 0.3) {
        template = fresh(anyoneLines);
      } else {
        template = fresh(switch (person) {
          Person.ines => inesLines,
          Person.kofi => kofiLines,
          Person.mei => meiLines,
          Person.tomasz => tomaszLines,
          Person.ravi || Person.you => raviLines,
        });
      }

      Attachment? attachment;
      final media = random.nextDouble();
      if (quotes == null &&
          ((person == Person.ravi && media < 0.12) ||
              (person == Person.kofi && media < 0.06))) {
        attachment = PhotoAttachment(
          seed: id,
          caption: fill(fresh(captionsLines), minute, night),
          aspect: pick(const [16 / 9, 3 / 2, 2.0]),
        );
      } else if (person == Person.mei && media < 0.08) {
        attachment = FileAttachment(
          name: random.nextBool()
              ? 'night_${night}_reduction_report.pdf'
              : '${pick(_targets).replaceAll(' ', '').toLowerCase()}'
                    '_coadd.fits',
          size: '${(1 + random.nextDouble() * 180).toStringAsFixed(1)} MB',
        );
      }

      final reactions = <Reaction>[];
      if (random.nextDouble() < 0.12) {
        final kinds = [...ReactionKind.values]..shuffle(random);
        for (final kind in kinds.take(1 + random.nextInt(3))) {
          reactions.add(Reaction(kind: kind, count: 1 + random.nextInt(5)));
        }
      }

      messages.add(
        ChannelMessage(
          id: id,
          author: person,
          day: day,
          minute: minute,
          dayLabel: _dayLabel(day, today),
          // A photo says what it shows; the photo is the message.
          text: switch (attachment) {
            PhotoAttachment(:final caption) => caption,
            _ => fill(template, minute, night),
          },
          quotes: quotes,
          attachment: attachment,
          reactions: reactions,
        ),
      );
    }
    return messages;
  }
}

const _targets = [
  'NGC 2516',
  'M83',
  'NGC 3372',
  'Omega Centauri',
  '47 Tuc',
  'NGC 6744',
  'M104',
  'NGC 1365',
  'the LMC bar',
  'NGC 2070',
  'IC 2602',
  'M4',
  'NGC 5128',
  'NGC 6302',
  'M8',
  'NGC 4755',
  'NGC 253',
  'M22',
  'NGC 300',
  'NGC 6397',
  'IC 4665',
  'NGC 1300',
  'M7',
  'NGC 3132',
  'NGC 6752',
];

const _filters = [
  "g'",
  "r'",
  "i'",
  "z'",
  'H-alpha',
  '[O III]',
  '[S II]',
  'B',
  'V',
];

/// Lines that reply to an earlier message.
const _quoteReplies = [
  'Following up on this one. Did it hold through the night?',
  'Same thing happened again tonight.',
  'Quoting this for the day crew, please read before your shift.',
  'Did we ever find out why?',
  'This is still the plan, right?',
  'Turns out this was the fix. Thanks for writing it down.',
  'Can we do this again on night {n}?',
  'Numbers look the same tonight, around {seeing} arcsec.',
  'Adding this to the runbook.',
  'Was this before or after we swapped in the {filter} filter?',
  'Bringing this back up, it matters for {target}.',
  'Agreed with this, and it worked again at {time}.',
];
