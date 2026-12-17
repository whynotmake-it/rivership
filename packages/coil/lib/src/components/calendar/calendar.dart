/// @docImport 'package:coil/calendar.dart';
/// @docImport 'package:coil/date_picker.dart';
library;

import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:coil/button.dart';
import 'package:coil/foundation.dart';
import 'package:coil/primitives.dart';
import 'package:coil/src/components/calendar/calendar_layout.dart';
import 'package:coil/src/components/calendar/calendar_months.dart';
import 'package:coil/src/components/calendar/calendar_weeks.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:motor/motor.dart';
import 'package:motor_widgets/motor_widgets.dart';

/// Display and accessibility labels for a [CoilCalendar] and [CoilDatePicker].
///
/// Defaults to English. The builders return what's shown, usually a [Text]
/// that the calendar styles. The `*Label` functions and strings are for screen
/// readers.
@immutable
class CoilCalendarLabels {
  /// Creates calendar labels.
  const CoilCalendarLabels({
    this.monthTitle = _monthTitle,
    this.weekday = _weekday,
    this.date = _date,
    this.dateLabel = _dateLabel,
    this.dayLabel = _dayLabel,
    this.previousMonthLabel = 'Previous month',
    this.nextMonthLabel = 'Next month',
    this.monthLabel = _monthLabel,
    this.monthName = _monthName,
    this.year = _year,
    this.yearLabel = _yearLabel,
    this.chooseMonthLabel = 'Choose a month and year',
    this.showDaysLabel = _showDaysLabel,
    this.confirm = const Text('Done'),
    this.time = const Text('Time'),
    this.timeLabel = 'Time',
    this.hourLabel = 'Hour',
    this.minuteLabel = 'Minute',
    this.periodLabel = 'AM/PM',
    this.summary = _summary,
    this.summaryLabel = _summaryLabel,
    this.previousYearLabel = 'Previous year',
    this.nextYearLabel = 'Next year',
  });

  /// Builds the draft summary shown on the leading side of a date picker's
  /// footer, like "Fri, Nov 22, 2019" (or "Fri, Nov 22, 2019, 9:30 AM" when
  /// picking a time).
  ///
  /// It names the draft so it stays readable however far the calendar has
  /// scrolled or zoomed; [summaryLabel] announces it. `use24HourFormat` is the
  /// locale's clock, as [MediaQuery.alwaysUse24HourFormatOf] reports.
  final Widget Function(
    DateTime value, {
    required bool withTime,
    required bool use24HourFormat,
  })
  summary;

  /// [summary] for screen readers, like "Selected: Friday, November 22,
  /// 2019".
  final String Function(
    DateTime value, {
    required bool withTime,
    required bool use24HourFormat,
  })
  summaryLabel;

  /// The previous-year button's label in the month view, for screen
  /// readers.
  final String previousYearLabel;

  /// The next-year button's label in the month view, for screen readers.
  final String nextYearLabel;

  /// The month title, like "November 2026".
  ///
  /// Tapping it zooms out to the month view; [monthLabel] announces it.
  ///
  /// Zooming out, the title turns into the [year]: the box narrows to it,
  /// holding the title's end in place, while this title blur-fades out
  /// over it. A month title that ends in the year, as "November 2026"
  /// does, keeps its year still and only the month leaves; one that leads
  /// with the year overlaps [year] while the zoom runs.
  final Widget Function(DateTime month) monthTitle;

  /// [monthTitle] and a month in the month view for screen readers, like
  /// "November 2026".
  ///
  /// Announced as the month changes.
  final String Function(DateTime month) monthLabel;

  /// A month's name in the month view, like "Nov", from 1 to 12.
  final Widget Function(int month) monthName;

  /// The title in the month view, like "2026": the year in view.
  ///
  /// Tapping it zooms back into the days; [yearLabel] announces it.
  final Widget Function(int year) year;

  /// [year] for screen readers, like "2026".
  final String Function(int year) yearLabel;

  /// What the month title does, for screen readers: a hint on the button
  /// that zooms out to the month view.
  final String chooseMonthLabel;

  /// What the [year] title does, for screen readers: a hint on the button
  /// that zooms back into the days of the month it's given, like "Back to
  /// the days of November 2026".
  final String Function(DateTime month) showDaysLabel;

  /// A date picker's confirming button, "Done", which sets the picked date
  /// and closes the sheet.
  ///
  /// Only the sheet has one; a popover applies each pick at once, with or
  /// without a time.
  final Widget confirm;

  /// The label beside a date picker's typed time field in a popover, "Time".
  ///
  /// Screen readers skip it because the field names itself.
  final Widget time;

  /// The typed time field's group name for screen readers.
  final String timeLabel;

  /// The hour segment or column's name for screen readers.
  final String hourLabel;

  /// The minute segment or column's name for screen readers.
  final String minuteLabel;

  /// The AM/PM segment or column's name for screen readers.
  final String periodLabel;

  /// A weekday's column heading, like "Mo", from [DateTime.weekday].
  final Widget Function(int weekday) weekday;

  /// A picked date in a date picker's trigger, like "November 14, 2026",
  /// with the time when the picker picks one.
  final Widget Function(
    DateTime value, {
    required bool withTime,
    required bool use24HourFormat,
  })
  date;

  /// [date] for screen readers.
  final String Function(
    DateTime value, {
    required bool withTime,
    required bool use24HourFormat,
  })
  dateLabel;

  /// A day's name for screen readers, like "Saturday, November 14, 2026".
  final String Function(DateTime day) dayLabel;

  /// The previous-month button's label for screen readers.
  final String previousMonthLabel;

  /// The next-month button's label for screen readers.
  final String nextMonthLabel;

  static const _months = [
    'January', 'February', 'March', 'April', 'May', 'June', 'July', //
    'August', 'September', 'October', 'November', 'December',
  ];

  static const _weekdays = [
    'Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', //
    'Sunday',
  ];

  static Widget _monthTitle(DateTime month) => Text(_monthLabel(month));

  static String _monthLabel(DateTime month) =>
      '${_months[month.month - 1]} ${month.year}';

  static Widget _monthName(int month) =>
      Text(_months[month - 1].substring(0, 3));

  static Widget _year(int year) => Text('$year');

  static String _yearLabel(int year) => '$year';

  static String _showDaysLabel(DateTime month) =>
      'Back to the days of ${_monthLabel(month)}';

  static Widget _summary(
    DateTime value, {
    required bool withTime,
    required bool use24HourFormat,
  }) {
    final date =
        '${_weekdays[value.weekday - 1].substring(0, 3)}, '
        '${_months[value.month - 1].substring(0, 3)} ${value.day}, '
        '${value.year}';
    if (!withTime) return Text(date);
    final time = _time(
      value.hour,
      value.minute,
      use24HourFormat: use24HourFormat,
    );
    return Text('$date, $time');
  }

  static String _summaryLabel(
    DateTime value, {
    required bool withTime,
    required bool use24HourFormat,
  }) {
    final day = 'Selected: ${_dayLabel(value)}';
    if (!withTime) return day;
    final time = _time(
      value.hour,
      value.minute,
      use24HourFormat: use24HourFormat,
    );
    return '$day, $time';
  }

  static String _time(
    int hour,
    int minute, {
    required bool use24HourFormat,
  }) {
    final minutes = minute.toString().padLeft(2, '0');
    if (use24HourFormat) return '${hour.toString().padLeft(2, '0')}:$minutes';
    final clock = hour % 12 == 0 ? 12 : hour % 12;
    // A no-break space: a wrapping summary never leaves AM or PM alone on
    // a line of its own.
    return '$clock:$minutes\u00A0${hour < 12 ? 'AM' : 'PM'}';
  }

  static Widget _weekday(int weekday) =>
      Text(_weekdays[weekday - 1].substring(0, 2));

  static Widget _date(
    DateTime value, {
    required bool withTime,
    required bool use24HourFormat,
  }) => Text(
    _dateLabel(value, withTime: withTime, use24HourFormat: use24HourFormat),
  );

  static String _dateLabel(
    DateTime value, {
    required bool withTime,
    required bool use24HourFormat,
  }) {
    final date = '${_months[value.month - 1]} ${value.day}, ${value.year}';
    if (!withTime) return date;
    final time = _time(
      value.hour,
      value.minute,
      use24HourFormat: use24HourFormat,
    );
    return '$date, $time';
  }

  static String _dayLabel(DateTime day) =>
      '${_weekdays[day.weekday - 1]}, ${_months[day.month - 1]} ${day.day}, '
      '${day.year}';
}

/// A month of days to pick one from.
///
/// The weeks scroll vertically and continuously, a week never shown twice
/// or left blank: each row belongs to the month whose 1st it holds, and
/// days of the neighbor months in the rows around it are muted against the
/// month the title names. The scroll carries on with the fling's own
/// momentum and comes to rest with a month's first row at the top, as the
/// end of that momentum; a release with no momentum, or a short fling,
/// springs to the nearest month on the theme's [CoilMotion.standard] spring. A
/// trackpad scrolls the same way, and a mouse wheel moves a month a notch.
/// The arrow buttons scroll a month on any device. A hovering pointer
/// lights days with a gliding highlight, and the picked day's fill glides
/// to the next pick. The month title follows the scroll: it names the
/// month in the middle of the grid, so it changes as the scroll passes it,
/// before it settles, with a blur-fade.
///
/// The title is a button: it zooms out to the month view, which scrolls
/// the same way through years of four rows of three months, opening on the
/// shown month's year. The arrows scroll a year there, and the title
/// follows the year in the middle. Picking a month zooms back into its
/// days.
///
/// The grid is one focus stop: the arrows move a day or a week, Home and
/// End go to the week's ends, PageUp and PageDown change the month (with
/// Shift, the year), and Enter or Space picks. Moving past the month
/// scrolls to the next. In the month view the arrows move a month (Up and
/// Down a row), PageUp and PageDown a year, Enter or Space picks, and
/// Escape goes back to the days.
///
/// Days are always square: as tall as the tier's control height and grown
/// with the text scale. The calendar is seven cells wide when it can
/// choose. It fills a wider space it's given (a sheet on a phone) until
/// the days are 20 % bigger, and centers in anything wider; it shares a
/// narrower one, shrinking the numbers if they don't fit. Each day takes
/// taps on its whole cell, so no point of the grid misses a day.
///
/// Days before [firstDate], after [lastDate] or for which [isDisabled]
/// returns true can't be picked. Dates are compared by day; their time is
/// ignored.
class CoilCalendar extends StatefulWidget {
  /// Creates a calendar.
  const CoilCalendar({
    required this.selected,
    required this.onSelected,
    super.key,
    this.initialMonth,
    this.firstDate,
    this.lastDate,
    this.isDisabled,
    this.firstDayOfWeek = DateTime.monday,
    this.labels = const CoilCalendarLabels(),
    this.autofocus = false,
    this.motion,
    this.onSubmitted,
  }) : assert(
         firstDayOfWeek >= DateTime.monday && firstDayOfWeek <= DateTime.sunday,
         'firstDayOfWeek must be DateTime.monday to DateTime.sunday.',
       );

  /// The picked day, or null.
  final DateTime? selected;

  /// Called with the day the user picks.
  ///
  /// When null, disables the calendar.
  final ValueChanged<DateTime>? onSelected;

  /// Called after [onSelected] when Enter picks the day, which also submits it.
  ///
  /// A date picker confirms with it; Space only picks.
  final ValueChanged<DateTime>? onSubmitted;

  /// The month shown first; the selected day's month, or today's, if null.
  final DateTime? initialMonth;

  /// The earliest day that can be picked.
  final DateTime? firstDate;

  /// The latest day that can be picked.
  final DateTime? lastDate;

  /// Returns true for days that can't be picked.
  final bool Function(DateTime day)? isDisabled;

  /// The weekday the rows start on, [DateTime.monday] to [DateTime.sunday].
  final int firstDayOfWeek;

  /// Month and weekday names.
  final CoilCalendarLabels labels;

  /// Whether the grid takes focus when first built.
  final bool autofocus;

  /// Overrides the theme's motion tokens.
  final CoilMotion? motion;

  /// How far the days sit inside a calendar's box at [context]: room for
  /// the focus ring around the edge days.
  ///
  /// Content that lines up with the days (a footer, a time band) insets this
  /// much from the calendar's edges.
  static double edgeInsetOf(BuildContext context) =>
      calendarWidths(context).inset;

  @override
  State<CoilCalendar> createState() => _CoilCalendarState();
}

/// Gives [child] a [CoilCalendar]'s width: seven days when it can choose,
/// more when stretched until the days are 20% bigger, and centered past that.
///
/// Put a calendar and what sits under it (like [CoilTimeColumns]) in one so
/// they share the width.
class CoilCalendarWidth extends StatelessWidget {
  /// Sizes [child] as wide as a calendar.
  const CoilCalendarWidth({required this.child, super.key});

  /// The calendar, and what shares its width.
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final widths = calendarWidths(context);
    return CalendarWidthBox(
      natural: widths.natural,
      max: widths.max,
      child: child,
    );
  }
}

/// Sizes a [CoilCalendar] from the [height] it has: wide enough that its
/// caption, weekday row, and six weeks are exactly [height] tall, so the
/// days (always square) are as big as that room allows.
///
/// The width follows from the rows: as wide as square days of that height
/// need, or wider, up to the days' natural side, where the parent allows; the
/// days stay square, centered in their cells.
///
/// For a window that is short and wide (a phone in landscape), where the
/// width is plentiful and the height isn't.
class CoilCalendarHeight extends StatelessWidget {
  /// Sizes [child] to [height].
  const CoilCalendarHeight({
    required this.height,
    required this.child,
    super.key,
  });

  /// The height the calendar fills.
  final double height;

  /// The calendar.
  final Widget child;

  /// The narrowest a day gets, as a share of its natural side.
  static const minCellScale = 0.5;

  @override
  Widget build(BuildContext context) {
    final widths = calendarWidths(context);
    return CalendarHeightBox(
      height: height,
      natural: widths.natural,
      inset: widths.inset,
      minCell: widths.cell * minCellScale,
      max: widths.max,
      child: CalendarFillsHeight(child: child),
    );
  }
}

/// The day of [date], at midnight.
DateTime _day(DateTime date) => DateTime(date.year, date.month, date.day);

DateTime _monthOf(DateTime date) => DateTime(date.year, date.month);

bool _sameDay(DateTime? a, DateTime? b) =>
    a != null &&
    b != null &&
    a.year == b.year &&
    a.month == b.month &&
    a.day == b.day;

/// The earliest month the days can reach without a `firstDate`.
final _earliest = DateTime(1);

class _CoilCalendarState extends State<CoilCalendar> {
  /// The month the days show, or are scrolling to: the one whose top is at
  /// the top of the grid when they rest.
  late DateTime _month = _clamp(
    _monthOf(widget.initialMonth ?? widget.selected ?? DateTime.now()),
  );

  /// The weeks the days scroll through.
  late CalendarWeeks _weeks = _makeWeeks();

  /// The weeks and row height the scroll offsets were last fitted to; when
  /// either changes the position is moved to the same place.
  CalendarWeeks? _fittedWeeks;

  /// The height of a row of days, from the last layout.
  double _row = 0;

  /// The month the title shows: the one whose chunk holds the middle of the
  /// grid, which changes mid-scroll, before [_month] does.
  late DateTime _title = _month;

  /// Whether the month view is zoomed out to.
  bool _monthsOpen = false;

  /// The month the title names in the month view: the keyboard's month in the
  /// year in the middle of the view.
  ///
  /// Zooming back in shows it.
  late DateTime _monthsTitle = _month;

  /// The open month view, new for each zoom out so it opens on the days'
  /// month.
  var _monthsView = GlobalKey<CalendarMonthViewState>();

  late final _snap = CalendarSnap(
    offsetOf: (index) => _weeks.layoutWeeksBefore(index) * _row,
    indexAt: (offset) =>
        _weeks.itemAtWeek(_row > 0 ? (offset / _row + 1e-6).floor() : 0),
  );
  late final _scroll = CalendarScrollController(
    snap: _snap,
    initialOffset: () => _offsetOf(_month),
  );
  final _active = CoilActiveItemController();

  /// The chunk the keyboard's day is in, which is the only one that follows
  /// [_active]: a day can be in the next month's chunk.
  int? _activeItem;
  final _focus = FocusNode(debugLabel: 'CoilCalendar');
  final _monthsFocus = FocusNode(debugLabel: 'CoilCalendar.months');

  /// Has focus while anything in the calendar does.
  final _within = FocusNode(
    debugLabel: 'CoilCalendar.within',
    canRequestFocus: false,
    skipTraversal: true,
  );

  CalendarWeeks _makeWeeks() => CalendarWeeks(
    firstMonth: switch (widget.firstDate) {
      final first? => _monthOf(first),
      null => _earliest,
    },
    lastMonth: switch (widget.lastDate) {
      final last? => _monthOf(last),
      null => null,
    },
    firstDayOfWeek: widget.firstDayOfWeek,
  );

  /// The scroll offset of [month]'s top.
  double _offsetOf(DateTime month) =>
      _snap.offsetOf(_weeks.indexOfMonth(month));

  @override
  void didUpdateWidget(CoilCalendar oldWidget) {
    super.didUpdateWidget(oldWidget);
    // A new first month or weekday moves where every month is; the next
    // layout puts the position back on the month.
    _weeks = _makeWeeks();
    _month = _title = _clamp(_month);
  }

  @override
  void dispose() {
    _scroll.dispose();
    _active.dispose();
    _focus.dispose();
    _monthsFocus.dispose();
    _within.dispose();
    super.dispose();
  }

  DateTime _clampDay(DateTime day) {
    if (widget.firstDate case final first?
        when _day(day).isBefore(_day(first))) {
      return _day(first);
    }
    if (widget.lastDate case final last? when _day(day).isAfter(_day(last))) {
      return _day(last);
    }
    return day;
  }

  bool _enabled(DateTime day) =>
      widget.onSelected != null &&
      _sameDay(day, _clampDay(day)) &&
      !(widget.isDisabled?.call(day) ?? false);

  bool _canShow(DateTime month) {
    if (widget.firstDate case final first?
        when month.isBefore(_monthOf(first))) {
      return false;
    }
    if (widget.lastDate case final last? when month.isAfter(_monthOf(last))) {
      return false;
    }
    return true;
  }

  DateTime _clamp(DateTime month) {
    if (widget.firstDate case final first?
        when month.isBefore(_monthOf(first))) {
      return _monthOf(first);
    }
    if (widget.lastDate case final last? when month.isAfter(_monthOf(last))) {
      return _monthOf(last);
    }
    return month;
  }

  /// Keeps the scroll position on the same weeks when what its offsets
  /// count has changed: the row height (the calendar was given another
  /// width) or the weeks themselves.
  void _fit(double row, CoilMotion motion) {
    final previous = _row;
    _row = row;
    _snap
      ..motion = motion.standard
      ..wheelThreshold = row / 2;
    if (_scroll.hasClients) {
      final position = _scroll.position;
      if (_fittedWeeks != _weeks) {
        position.correctPixels(_offsetOf(_month));
      } else if (previous > 0 && previous != row) {
        position.correctPixels(position.pixels * row / previous);
      }
    }
    _fittedWeeks = _weeks;
  }

  /// Scrolls to [month]: on the [CoilMotion.standard] spring to a neighbor,
  /// keeping the speed it's moving at, in one step (a cut) further away.
  void _turnTo(DateTime month) {
    if (!_scroll.hasClients) {
      _title = month;
      return;
    }
    final position = _scroll.position as CalendarScrollPosition;
    final index = _weeks.indexOfMonth(month);
    final target = _snap.offsetOf(index);
    if ((index - _snap.nearestIndex(position.pixels)).abs() > 1) {
      position.jumpTo(target);
      return;
    }
    final motion = CoilTheme.motionOf(context, override: widget.motion);
    position.glideTo(target, motion.standard);
  }

  /// The days moved: the title follows the month whose chunk holds the
  /// middle of the grid, and once they settle, the month at the top is the
  /// month.
  bool _onScroll(ScrollNotification notification) {
    final metrics = notification.metrics;
    if (notification.depth != 0 || metrics.axis != Axis.vertical || _row <= 0) {
      return false;
    }
    // Rows are counted from the top of the list. The middle of the six
    // rows in view is three rows down.
    final middle = _weeks.itemAtWeek(
      (metrics.pixels / _row + CalendarWeeks.visibleRows / 2 + 1e-6).floor(),
    );
    final month = _clamp(_weeks.monthAt(middle));
    if (notification is ScrollUpdateNotification && month != _title) {
      setState(() => _title = month);
    }
    if (notification is ScrollEndNotification) {
      // A wheel's tick ends before the spring that follows it begins.
      final nearest = _snap.nearestIndex(metrics.pixels);
      if ((metrics.pixels - _snap.offsetOf(nearest)).abs() > 1) return false;
      final settled = _clamp(_weeks.monthAt(nearest));
      if (settled != _month) {
        setState(() => _month = _title = settled);
        _active.clear();
      } else if (settled != _title) {
        setState(() => _title = settled);
      }
    }
    return false;
  }

  /// Zooms out to the month view, or back into the days of the month the
  /// title names.
  void _toggleMonths() =>
      _monthsOpen ? _pickMonth(_monthsTitle) : _showMonths(open: true);

  void _showMonths({required bool open}) {
    if (open == _monthsOpen) return;
    // Focus moves with the view when it was in the calendar.
    final hadFocus = _within.hasFocus;
    setState(() {
      _monthsOpen = open;
      if (open) {
        _monthsTitle = _month;
        _monthsView = GlobalKey<CalendarMonthViewState>();
      }
    });
    if (!hadFocus) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      (open ? _monthsFocus : _focus).requestFocus();
    });
  }

  /// A month picked in the month view: zoom back into its days.
  void _pickMonth(DateTime month) {
    final target = _clamp(month);
    setState(() => _month = _title = target);
    _active.clear();
    if (_scroll.hasClients) _scroll.position.jumpTo(_offsetOf(target));
    _showMonths(open: false);
  }

  void _showMonth(int step) {
    final month = DateTime(_month.year, _month.month + step);
    if (!_canShow(month)) return;
    setState(() => _month = month);
    _active.clear();
    _turnTo(month);
  }

  void _pick(DateTime day, {required bool touch}) {
    if (!_enabled(day)) return;
    // A finger's pick ticks, as a platform picker does (iOS only by
    // default; see CoilHaptics.platform). Enter, Space and clicks don't.
    if (touch) unawaited(CoilHaptics.play(context, CoilHapticEvent.pick));
    widget.onSelected?.call(day);
  }

  /// The day the keyboard acts on: the active cell, else the selected day
  /// or the first in-range day of the month.
  DateTime get _current {
    if (_active.index case final index?) {
      if (_activeItem case final item?) return _weeks.day(item, index);
    }
    final selected = widget.selected;
    return _clampDay(
      selected != null && _monthOf(selected) == _month ? selected : _month,
    );
  }

  void _moveTo(DateTime day) {
    final month = _monthOf(day);
    if (!_canShow(month)) return;
    final place = _weeks.locate(_clampDay(day));
    if (place == null) return;
    final turn = month != _month;
    setState(() {
      _month = month;
      _activeItem = place.item;
    });
    if (turn) _turnTo(month);
    _active.activate(place.index, via: CoilModality.keyboard);
  }

  void _moveDays(int days) {
    final day = _current;
    _moveTo(DateTime(day.year, day.month, day.day + days));
  }

  void _moveMonths(int months) {
    final day = _current;
    final month = DateTime(day.year, day.month + months);
    final last = DateTime(month.year, month.month + 1, 0).day;
    _moveTo(DateTime(month.year, month.month, day.day.clamp(1, last)));
  }

  void _pickCurrent({bool submit = false}) {
    final day = _current;
    if (!_enabled(day)) return;
    _pick(day, touch: false);
    if (submit) widget.onSubmitted?.call(day);
  }

  @override
  Widget build(BuildContext context) {
    final metrics = CoilTheme.metricsOf(context);
    final text = CoilTheme.textOf(context);
    final motion = CoilTheme.motionOf(context, override: widget.motion);
    final labels = widget.labels;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    // The inset is room for the focus ring around the edge cells, inside
    // the scroll view's clip.
    final widths = calendarWidths(context);
    final cell = widths.cell;
    final inset = widths.inset;

    // The arrows scroll a month of days, or a year of months.
    VoidCallback? turn(int step) {
      if (widget.onSelected == null) return null;
      if (_monthsOpen) {
        final year = _monthsTitle.year + step;
        if (!_canShow(DateTime(year, step < 0 ? 12 : 1))) return null;
        return () => _monthsView.currentState?.turn(step);
      }
      if (!_canShow(DateTime(_month.year, _month.month + step))) return null;
      return () => _showMonth(step);
    }

    final arrows = [
      CoilButton.icon(
        variant: CoilButtonVariant.ghost,
        size: CoilSize.compact,
        onPressed: turn(-1),
        semanticLabel: _monthsOpen
            ? labels.previousYearLabel
            : labels.previousMonthLabel,
        icon: const CoilIcon(CoilIconRole.chevronUp),
      ),
      CoilButton.icon(
        variant: CoilButtonVariant.ghost,
        size: CoilSize.compact,
        onPressed: turn(1),
        semanticLabel: _monthsOpen
            ? labels.nextYearLabel
            : labels.nextMonthLabel,
        icon: const CoilIcon(CoilIconRole.chevronDown),
      ),
    ];
    // The title's text starts where the days start, and the arrows'
    // glyphs end where they end: both are ghost buttons, so their padding
    // hangs outside the grid rather than pushing the text in.
    final compact = CoilTheme.metricsOf(context, size: CoilSize.compact);
    final titleBleed = metrics.itemPaddingX;
    final arrowExtent = math.max(compact.controlHeight, compact.minHitTarget);
    final arrowGlyph = MediaQuery.textScalerOf(context).scale(compact.iconSize);
    final arrowBleed = math.max(0, (arrowExtent - arrowGlyph) / 2).toDouble();
    final direction = rtl ? -1.0 : 1.0;
    final header = Padding(
      padding: EdgeInsets.symmetric(horizontal: inset),
      child: Row(
        children: [
          Flexible(
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: Transform.translate(
                offset: Offset(-titleBleed * direction, 0),
                child: _MonthTitle(
                  title: _monthsOpen ? _monthsTitle : _title,
                  labels: labels,
                  open: _monthsOpen,
                  motion: widget.motion,
                  onPressed: widget.onSelected == null ? null : _toggleMonths,
                ),
              ),
            ),
          ),
          // A month of days in the day view, a year of months in the month
          // view.
          Transform.translate(
            offset: Offset(arrowBleed * direction, 0),
            child: Row(mainAxisSize: MainAxisSize.min, children: arrows),
          ),
        ],
      ),
    );

    final weekdays = Padding(
      padding: EdgeInsets.symmetric(horizontal: inset),
      child: ExcludeSemantics(
        child: Row(
          children: [
            for (var i = 0; i < 7; i++)
              Expanded(
                child: Center(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: DefaultTextStyle(
                      textAlign: TextAlign.center,
                      style: text.muted.caption,
                      maxLines: 1,
                      softWrap: false,
                      child: labels.weekday(
                        (widget.firstDayOfWeek - 1 + i) % 7 + 1,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );

    final pager = NotificationListener<ScrollNotification>(
      onNotification: _onScroll,
      // Rows as tall as the columns are wide: every day is square.
      child: CalendarGridBox(
        cell: cell,
        inset: inset,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final row = constraints.maxHeight / CalendarWeeks.visibleRows;
            _fit(row, motion);
            // The view is exactly the six rows; each chunk clips itself
            // (CalendarWindowClip), so the focus ring can reach out.
            return CustomScrollView(
              controller: _scroll,
              clipBehavior: Clip.none,
              scrollCacheExtent: const ScrollCacheExtent.pixels(0),
              // Hands drags off to a sheet it sits in.
              scrollBehavior: CoilSheetRoute.scrollBehaviorOf(context),
              physics: CalendarSnapPhysics(snap: _snap),
              slivers: [
                CalendarChunkList(
                  weeks: _weeks,
                  rowExtent: row,
                  delegate: SliverChildBuilderDelegate(
                    (context, item) =>
                        _chunk(item, cell: cell, inset: inset, motion: motion),
                    childCount: _weeks.itemCount,
                    addAutomaticKeepAlives: false,
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );

    // Given its height (CalendarHeightBox), the weeks share what the
    // caption and the weekday row leave.
    final fill = CalendarFillsHeight.of(context);
    Widget grow(Widget child) => fill ? Expanded(child: child) : child;
    final days = Column(
      mainAxisSize: fill ? MainAxisSize.max : MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: metrics.gap,
      children: [
        weekdays,
        grow(
          Shortcuts(
            shortcuts: {
              SingleActivator(
                rtl
                    ? LogicalKeyboardKey.arrowRight
                    : LogicalKeyboardKey.arrowLeft,
              ): const _DaysIntent(
                -1,
              ),
              SingleActivator(
                rtl
                    ? LogicalKeyboardKey.arrowLeft
                    : LogicalKeyboardKey.arrowRight,
              ): const _DaysIntent(
                1,
              ),
              const SingleActivator(LogicalKeyboardKey.arrowUp):
                  const _DaysIntent(-7),
              const SingleActivator(LogicalKeyboardKey.arrowDown):
                  const _DaysIntent(7),
              const SingleActivator(LogicalKeyboardKey.home):
                  const _WeekEdgeIntent(last: false),
              const SingleActivator(LogicalKeyboardKey.end):
                  const _WeekEdgeIntent(last: true),
              const SingleActivator(LogicalKeyboardKey.pageUp):
                  const _MonthsIntent(-1),
              const SingleActivator(LogicalKeyboardKey.pageDown):
                  const _MonthsIntent(1),
              const SingleActivator(LogicalKeyboardKey.pageUp, shift: true):
                  const _MonthsIntent(-12),
              const SingleActivator(LogicalKeyboardKey.pageDown, shift: true):
                  const _MonthsIntent(12),
              const SingleActivator(LogicalKeyboardKey.enter):
                  const _SubmitIntent(),
              const SingleActivator(LogicalKeyboardKey.numpadEnter):
                  const _SubmitIntent(),
              const SingleActivator(LogicalKeyboardKey.space):
                  const ActivateIntent(),
            },
            child: Actions(
              actions: {
                _DaysIntent: CallbackAction<_DaysIntent>(
                  onInvoke: (intent) => _moveDays(intent.days),
                ),
                _WeekEdgeIntent: CallbackAction<_WeekEdgeIntent>(
                  onInvoke: (intent) {
                    final fromStart =
                        (_current.weekday - widget.firstDayOfWeek) % 7;
                    _moveDays(intent.last ? 6 - fromStart : -fromStart);
                    return null;
                  },
                ),
                _MonthsIntent: CallbackAction<_MonthsIntent>(
                  onInvoke: (intent) => _moveMonths(intent.months),
                ),
                _SubmitIntent: CallbackAction<_SubmitIntent>(
                  onInvoke: (_) => _pickCurrent(submit: true),
                ),
                ActivateIntent: CallbackAction<ActivateIntent>(
                  onInvoke: (_) => _pickCurrent(),
                ),
              },
              child: Focus(
                focusNode: _focus,
                autofocus: widget.autofocus,
                // The current day, not a second unnamed node, reports focus.
                includeSemantics: false,
                canRequestFocus: widget.onSelected != null,
                onFocusChange: (focused) {
                  // The ring shows where the keyboard is; it starts on the
                  // selected day.
                  if (focused &&
                      _active.index == null &&
                      CoilInputModality.instance.value ==
                          CoilModality.keyboard) {
                    _moveTo(_current);
                  }
                  setState(() {});
                },
                child: Semantics(container: true, child: pager),
              ),
            ),
          ),
        ),
      ],
    );

    // Seven cells wide when the calendar can choose; it fills a wider
    // space it's given up to its max and centers past it, and shares a
    // narrower one.
    final calendar = CoilCalendarWidth(
      child: Column(
        mainAxisSize: fill ? MainAxisSize.max : MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: metrics.gap,
        children: [
          header,
          grow(
            _CalendarZoom(
              open: _monthsOpen,
              motion: widget.motion,
              days: days,
              months: (context) => CalendarMonthView(
                key: _monthsView,
                month: _month,
                selected: widget.selected,
                firstMonth: switch (widget.firstDate) {
                  final first? => _monthOf(first),
                  null => null,
                },
                lastMonth: switch (widget.lastDate) {
                  final last? => _monthOf(last),
                  null => null,
                },
                monthName: labels.monthName,
                monthLabel: labels.monthLabel,
                inset: inset,
                focusNode: _monthsFocus,
                motion: widget.motion,
                onPicked: _pickMonth,
                onShown: (month) {
                  if (month != _monthsTitle) {
                    setState(() => _monthsTitle = month);
                  }
                },
              ),
            ),
          ),
        ],
      ),
    );
    // Include the year arrows and the title. Only a subsequent Escape
    // should reach the enclosing date picker's dismiss shortcut.
    return Shortcuts(
      shortcuts: {
        if (_monthsOpen)
          const SingleActivator(
            LogicalKeyboardKey.escape,
            includeRepeats: false,
          ): const _CloseMonthsIntent(),
      },
      child: Actions(
        actions: {
          _CloseMonthsIntent: CallbackAction<_CloseMonthsIntent>(
            onInvoke: (_) => _toggleMonths(),
          ),
        },
        child: Focus(
          focusNode: _within,
          canRequestFocus: false,
          skipTraversal: true,
          child: calendar,
        ),
      ),
    );
  }

  /// One chunk: the week rows of the month at [item] (see [CalendarWeeks]).
  ///
  /// Only the chunk the keyboard's day is in follows the keyboard.
  Widget _chunk(
    int item, {
    required double cell,
    required double inset,
    required CoilMotion motion,
  }) {
    final theme = CoilTheme.of(context);
    final colors = theme.colors;
    final metrics = CoilTheme.metricsOf(context);
    final radius = theme.shape.radii(metrics.tier).item;
    final current = item == _activeItem;
    final selectedIndex = switch (widget.selected) {
      final day? when _weeks.locate(day)?.item == item =>
        _weeks.locate(day)!.index,
      _ => null,
    };
    final days = Column(
      children: [
        for (var week = 0; week < _weeks.rowsOf(item); week++)
          Expanded(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var weekday = 0; weekday < 7; weekday++)
                  Expanded(
                    child: _cellAt(
                      item,
                      week * 7 + weekday,
                      cell,
                      selectedIndex,
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
    final ring = current && _focus.hasFocus && _active.keyboardDriven;
    return CalendarWindowClip(
      controller: _scroll,
      offset: _weeks.layoutWeeksBefore(item) * _row,
      height: _row * CalendarWeeks.visibleRows,
      bleed: ring ? inset : 0,
      child: CalendarInsetHit(
        inset: inset,
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: inset),
          child: CalendarHoverGrid(
            activeItem: current ? _active : null,
            child: ListenableBuilder(
              listenable: _active,
              builder: (context, child) => CoilHoverHighlight(
                radius: radius,
                motion: widget.motion,
                selectedColor: colors.primary.hover,
                background: [
                  CoilHighlight(
                    debugLabel: 'CoilCalendar.selected',
                    target: selectedIndex,
                    fadeIn: false,
                    motion: motion.standard,
                    exitMotion: motion.fadeExit,
                    exitTravelMotion: motion.standard,
                    fade: motion.fade,
                    decoration: ShapeDecoration(
                      color: colors.foreground,
                      shape: RoundedSuperellipseBorder(
                        borderRadius: BorderRadius.circular(radius),
                      ),
                    ),
                  ),
                ],
                foreground: [
                  CoilHighlight(
                    debugLabel: 'CoilCalendar.ring',
                    target: current && _focus.hasFocus && _active.keyboardDriven
                        ? _active.index
                        : null,
                    fadeIn: false,
                    motion: motion.quick,
                    exitMotion: motion.fadeExit,
                    exitTravelMotion: motion.quick,
                    fade: motion.fade,
                    inflate: theme.focusRing.extent,
                    decoration: theme.focusRing.decorationAround(
                      colors,
                      radius: radius,
                    ),
                  ),
                ],
                child: child!,
              ),
              child: days,
            ),
          ),
        ),
      ),
    );
  }

  Widget _cellAt(int item, int index, double cell, int? selected) {
    final day = _weeks.day(item, index);
    final enabled = _enabled(day);
    return _Day(
      index: index,
      day: day,
      extent: cell,
      label: widget.labels.dayLabel(day),
      // Muted against the month the title names, so a day is never muted
      // in one month's rows and bright in the next's.
      outside: _monthOf(day) != _title,
      today: _sameDay(day, DateTime.now()),
      selected: index == selected,
      focused: _focus.hasPrimaryFocus && _sameDay(day, _current),
      onPressed: enabled
          ? () => _pick(
              day,
              touch: !CoilInputModality.canHover(
                CoilInputModality.instance.lastPointerKind ??
                    PointerDeviceKind.touch,
              ),
            )
          : null,
    );
  }
}

/// One day's cell: its number, muted outside the month, semibold today and
/// inverted when selected.
///
/// The grid's layer paints the fills on a square of [extent] (smaller in a
/// narrower column) in the middle of the cell; the whole cell takes the tap.
class _Day extends StatefulWidget {
  const _Day({
    required this.index,
    required this.day,
    required this.extent,
    required this.label,
    required this.outside,
    required this.today,
    required this.selected,
    required this.focused,
    required this.onPressed,
  });

  final int index;
  final DateTime day;
  final double extent;
  final String label;
  final bool outside;
  final bool today;
  final bool selected;
  final bool focused;
  final VoidCallback? onPressed;

  @override
  State<_Day> createState() => _DayState();
}

class _DayState extends State<_Day> {
  final _states = WidgetStatesController();

  @override
  void dispose() {
    _states.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = CoilTheme.of(context).colors;
    final metrics = CoilTheme.metricsOf(context);
    final text = CoilTheme.textOf(context);
    final enabled = widget.onPressed != null;
    final color = widget.selected
        ? colors.background
        : widget.outside
        ? colors.mutedForeground
        : colors.foreground;
    return Semantics(
      button: true,
      selected: widget.selected,
      focused: widget.focused ? true : null,
      enabled: enabled,
      label: widget.label,
      excludeSemantics: true,
      onTap: widget.onPressed,
      child: CoilInteractionDetector(
        states: _states,
        enabled: enabled,
        onTap: widget.onPressed,
        excludeFromSemantics: true,
        child: CoilHoverExclude(
          excluding: !enabled,
          child: Center(
            // A square of the natural side, or of the cell's smaller side
            // (the rows of a calendar sized from its height are shorter than
            // its columns are wide).
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: widget.extent,
                maxHeight: widget.extent,
              ),
              child: AspectRatio(
                aspectRatio: 1,
                child: CoilHoverItem(
                  index: widget.index,
                  enabled: enabled,
                  child: Opacity(
                    opacity: enabled ? 1 : metrics.disabledOpacity,
                    child: Center(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          '${widget.day.day}',
                          maxLines: 1,
                          softWrap: false,
                          style: text.body.tabular.copyWith(
                            fontWeight: widget.today || widget.selected
                                ? text.emphasis
                                : text.body.fontWeight,
                            color: color,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CloseMonthsIntent extends Intent {
  const _CloseMonthsIntent();
}

/// Moves the keyboard's day by [days]: the arrow keys.
class _DaysIntent extends Intent {
  const _DaysIntent(this.days);

  final int days;
}

/// Moves the keyboard's day to the start or [last] day of its week: Home
/// and End.
class _WeekEdgeIntent extends Intent {
  const _WeekEdgeIntent({required this.last});

  final bool last;
}

/// Moves the keyboard's day by [months], scrolling to it: Page Up and
/// Page Down, with Shift for a year.
class _MonthsIntent extends Intent {
  const _MonthsIntent(this.months);

  final int months;
}

/// Picks the keyboard's day and submits it: Enter.
class _SubmitIntent extends Intent {
  const _SubmitIntent();
}

/// The month title: a button that zooms out to the month view, with a chevron
/// that turns as it opens.
///
/// A new month's name blur-fades in as the old one leaves, and the button
/// springs to its width. In the month view it shows only the year: zooming out,
/// the month leaves and the button narrows to the year ([_ZoomTitle]).
class _MonthTitle extends StatelessWidget {
  const _MonthTitle({
    required this.title,
    required this.labels,
    required this.open,
    required this.motion,
    required this.onPressed,
  });

  /// The month the title names: the days' month, or in the month view the
  /// keyboard's month, which it zooms back into.
  final DateTime title;
  final CoilCalendarLabels labels;
  final bool open;
  final CoilMotion? motion;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final theme = CoilTheme.of(context);
    final colors = theme.colors;
    final metrics = CoilTheme.metricsOf(context);
    final compact = CoilTheme.metricsOf(context, size: CoilSize.compact);
    final text = CoilTheme.textOf(context);
    final motion = CoilTheme.motionOf(context, override: this.motion);
    final radius = theme.shape.radii(metrics.tier).item;

    // A new month or year swaps in with the blur-fade.
    Widget switcher({required Object key, required Widget child}) =>
        MotionSizeSwitcher(
          motion: motion.fade,
          exitMotion: motion.fadeExit,
          sizeMotion: motion.standard,
          // A shorter name takes its size at once; the old one fades out
          // over it.
          immediateResize: true,
          alignment: AlignmentDirectional.centerStart,
          clipBehavior: Clip.none,
          debugLabel: 'CoilCalendar.title',
          transitionBuilder: CoilBlurFade.transition(
            blur: CoilBlurFade.defaultBlur / 2,
            scale: 1,
          ),
          child: KeyedSubtree(
            key: ValueKey(key),
            child: DefaultTextStyle(
              style: text.body.copyWith(
                fontWeight: text.emphasis,
                color: colors.foreground,
              ),
              maxLines: 1,
              softWrap: false,
              // Large text in a narrow calendar shrinks the title rather
              // than cut off the year.
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: AlignmentDirectional.centerStart,
                child: child,
              ),
            ),
          ),
        );

    return Semantics(
      container: true,
      button: true,
      enabled: onPressed != null,
      expanded: open,
      liveRegion: true,
      label: open ? labels.yearLabel(title.year) : labels.monthLabel(title),
      hint: open ? labels.showDaysLabel(title) : labels.chooseMonthLabel,
      onTap: onPressed,
      child: CoilInteraction(
        onPressed: onPressed,
        minHitTarget: compact.minHitTarget,
        excludeFromSemantics: true,
        builder: (context, states, _) {
          final hovered = states.contains(WidgetState.hovered);
          final pressed = states.contains(WidgetState.pressed);
          final fill = pressed ? colors.pressed : colors.hover;
          final visual = CoilFocusRing(
            visible: states.contains(WidgetState.focused),
            borderRadius: BorderRadius.circular(radius),
            child: SingleMotionBuilder(
              value: hovered || pressed ? 1 : 0,
              motion: hovered || pressed ? motion.fade : motion.fadeExit,
              debugLabel: 'CoilCalendar.title.hover',
              builder: (context, lit, child) => DecoratedBox(
                decoration: ShapeDecoration(
                  color: fill.withValues(alpha: fill.a * lit.clamp(0.0, 1.0)),
                  shape: RoundedSuperellipseBorder(
                    borderRadius: BorderRadius.circular(radius),
                  ),
                ),
                child: child,
              ),
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: compact.controlHeight),
                child: Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: metrics.itemPaddingX,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    spacing: compact.gap,
                    children: [
                      Flexible(
                        child: _ZoomTitle(
                          open: open,
                          motion: motion,
                          edge: metrics.itemPaddingX,
                          month: switcher(
                            key: title,
                            child: labels.monthTitle(title),
                          ),
                          year: switcher(
                            key: title.year,
                            child: labels.year(title.year),
                          ),
                        ),
                      ),
                      IconTheme(
                        data: IconThemeData(
                          size: compact.iconSize,
                          applyTextScaling: true,
                          color: colors.mutedForeground,
                          weight: CoilIconWeight.emphasis,
                        ),
                        child: SingleMotionBuilder(
                          value: open ? 0.5 : 0,
                          motion: open ? motion.standard : motion.standardExit,
                          debugLabel: 'CoilCalendar.title.chevron',
                          child: const CoilIcon(CoilIconRole.chevronDown),
                          builder: (context, turns, child) => Transform.rotate(
                            angle: turns * 2 * math.pi,
                            child: child,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
          // Keep the interaction's focus semantics, not the animated text.
          return ExcludeSemantics(child: visual);
        },
      ),
    );
  }
}

/// The title's zoom between the month title ("November 2026") and the year
/// alone ("2026").
///
/// Its width springs from one to the other on [CoilMotion.standard] while the
/// month title blur-fades out on [CoilMotion.fade] over the year, which shows
/// at once; zooming in runs it back, the year staying until the month title is
/// in. Both hold the box's end, so the year a month title ends with stays still
/// while the month leaves past the start, fading out over the button's padding
/// ([edge]).
class _ZoomTitle extends StatelessWidget {
  const _ZoomTitle({
    required this.open,
    required this.motion,
    required this.edge,
    required this.month,
    required this.year,
  });

  final bool open;
  final CoilMotion motion;
  final double edge;
  final Widget month;
  final Widget year;

  @override
  Widget build(BuildContext context) {
    final reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    return SingleMotionBuilder(
      value: open ? 1 : 0,
      motion: open ? motion.standard : motion.standardExit,
      debugLabel: 'CoilCalendar.title.zoom',
      builder: (context, width, _) => SingleMotionBuilder(
        value: open ? 1 : 0,
        motion: open ? motion.fade : motion.fadeExit,
        debugLabel: 'CoilCalendar.title.zoomFade',
        builder: (context, fade, _) {
          final gone = fade.clamp(0.0, 1.0);
          final sigma = reduce ? 0.0 : CoilBlurFade.defaultBlur / 2 * gone;
          // At rest, only the title in view is built.
          final monthShown = !open || gone < 1 || width < 1;
          final yearShown = open || gone > 0 || width > 0;
          return _ZoomTitleBox(
            progress: width,
            edge: edge,
            textDirection: Directionality.of(context),
            children: [
              if (yearShown) year else const SizedBox.shrink(),
              // CoilBlurFade's blur-fade, drawn here so the title keeps one
              // blur-fade, the switcher's, while it's at rest.
              if (monthShown)
                Opacity(
                  opacity: 1 - gone,
                  child: ImageFiltered(
                    enabled: sigma > 0.01,
                    imageFilter: ImageFilter.blur(sigmaX: sigma, sigmaY: sigma),
                    child: month,
                  ),
                )
              else
                const SizedBox.shrink(),
            ],
          );
        },
      ),
    );
  }
}

/// Lays out the year and the month title at their own widths and takes a width
/// [progress] of the way from the month title's (0) to the year's (1), both at
/// its end.
///
/// What reaches past its start fades out over [edge].
class _ZoomTitleBox extends MultiChildRenderObjectWidget {
  const _ZoomTitleBox({
    required this.progress,
    required this.edge,
    required this.textDirection,
    required super.children,
  });

  final double progress;
  final double edge;
  final TextDirection textDirection;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderZoomTitleBox(
    progress: progress,
    edge: edge,
    textDirection: textDirection,
  );

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderZoomTitleBox renderObject,
  ) {
    renderObject
      ..progress = progress
      ..edge = edge
      ..textDirection = textDirection;
  }
}

class _ZoomTitleParentData extends ContainerBoxParentData<RenderBox> {}

class _RenderZoomTitleBox extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _ZoomTitleParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _ZoomTitleParentData> {
  _RenderZoomTitleBox({
    required this._progress,
    required this._edge,
    required this._textDirection,
  });

  double _progress;
  double get progress => _progress;
  set progress(double value) {
    if (value == _progress) return;
    _progress = value;
    markNeedsLayout();
  }

  double _edge;
  double get edge => _edge;
  set edge(double value) {
    if (value == _edge) return;
    _edge = value;
    markNeedsPaint();
  }

  TextDirection _textDirection;
  TextDirection get textDirection => _textDirection;
  set textDirection(TextDirection value) {
    if (value == _textDirection) return;
    _textDirection = value;
    markNeedsLayout();
  }

  final _clip = LayerHandle<ClipRectLayer>();
  final _mask = LayerHandle<ShaderMaskLayer>();

  /// Whether a child reaches past the start, which then fades out.
  bool _overflows = false;

  @override
  bool get alwaysNeedsCompositing => _overflows;

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _ZoomTitleParentData) {
      child.parentData = _ZoomTitleParentData();
    }
  }

  RenderBox get _year => firstChild!;
  RenderBox get _month => lastChild!;

  double _width(double year, double month) =>
      month + (year - month) * _progress;

  @override
  double computeMinIntrinsicWidth(double height) => _width(
    _year.getMinIntrinsicWidth(height),
    _month.getMinIntrinsicWidth(height),
  );

  @override
  double computeMaxIntrinsicWidth(double height) => _width(
    _year.getMaxIntrinsicWidth(height),
    _month.getMaxIntrinsicWidth(height),
  );

  @override
  double computeMinIntrinsicHeight(double width) => math.max(
    _year.getMinIntrinsicHeight(width),
    _month.getMinIntrinsicHeight(width),
  );

  @override
  double computeMaxIntrinsicHeight(double width) => math.max(
    _year.getMaxIntrinsicHeight(width),
    _month.getMaxIntrinsicHeight(width),
  );

  @override
  double? computeDistanceToActualBaseline(TextBaseline baseline) =>
      defaultComputeDistanceToHighestActualBaseline(baseline);

  Size _sizeFor(BoxConstraints constraints, Size year, Size month) =>
      constraints.constrain(
        Size(
          math.max(0, _width(year.width, month.width)),
          math.max(year.height, month.height),
        ),
      );

  @override
  Size computeDryLayout(BoxConstraints constraints) {
    final loose = constraints.loosen();
    return _sizeFor(
      constraints,
      _year.getDryLayout(loose),
      _month.getDryLayout(loose),
    );
  }

  @override
  void performLayout() {
    final loose = constraints.loosen();
    _year.layout(loose, parentUsesSize: true);
    _month.layout(loose, parentUsesSize: true);
    size = _sizeFor(constraints, _year.size, _month.size);
    for (final child in [_year, _month]) {
      (child.parentData! as _ZoomTitleParentData).offset = Offset(
        _textDirection == TextDirection.rtl ? 0 : size.width - child.size.width,
        (size.height - child.size.height) / 2,
      );
    }
    final overflows =
        _year.size.width > size.width || _month.size.width > size.width;
    if (overflows != _overflows) {
      _overflows = overflows;
      markNeedsCompositingBitsUpdate();
    }
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    if (!_overflows) {
      _clip.layer = null;
      _mask.layer = null;
      defaultPaint(context, offset);
      return;
    }
    // Past the start, a gradient over the edge fades the leaving month
    // out; nothing shows beyond it. The other sides leave room for the
    // blur.
    final rtl = _textDirection == TextDirection.rtl;
    final spread = size.height;
    final rect = rtl
        ? Rect.fromLTRB(
            -spread,
            -spread,
            size.width + edge,
            size.height + spread,
          )
        : Rect.fromLTRB(
            -edge,
            -spread,
            size.width + spread,
            size.height + spread,
          );
    final fade = edge / rect.width;
    _mask.layer = (_mask.layer ?? ShaderMaskLayer())
      ..shader = LinearGradient(
        begin: rtl ? Alignment.centerRight : Alignment.centerLeft,
        end: rtl ? Alignment.centerLeft : Alignment.centerRight,
        colors: const [Color(0x00000000), Color(0xFF000000)],
        stops: [0, fade],
      ).createShader(Offset.zero & rect.size)
      ..maskRect = rect.shift(offset)
      ..blendMode = BlendMode.dstIn;
    // The mask only fades inside its rect; the clip drops the rest.
    _clip.layer = context.pushClipRect(
      needsCompositing,
      offset,
      rect,
      (context, offset) =>
          context.pushLayer(_mask.layer!, defaultPaint, offset),
      oldLayer: _clip.layer,
    );
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      false;

  @override
  void dispose() {
    _clip.layer = null;
    _mask.layer = null;
    super.dispose();
  }
}

/// The day grid and the month view in one place: zooming out, the days shrink
/// toward the title and fade as the months settle in from a little larger;
/// zooming in runs it back.
///
/// The scale springs on [CoilMotion.standard] (none under reduced motion) and
/// the opacity on [CoilMotion.fade]. Whichever is hidden takes no pointer,
/// focus or semantics; the month view is only built while it shows. The days
/// keep their layout, so the calendar's height never changes.
class _CalendarZoom extends StatelessWidget {
  const _CalendarZoom({
    required this.open,
    required this.motion,
    required this.days,
    required this.months,
  });

  final bool open;
  final CoilMotion? motion;
  final Widget days;
  final WidgetBuilder months;

  /// How much the leaving view shrinks, and the arriving one starts larger.
  static const depth = 0.1;

  @override
  Widget build(BuildContext context) {
    final motion = CoilTheme.motionOf(context, override: this.motion);
    // The title's corner: the top start.
    final origin = Directionality.of(context) == TextDirection.rtl
        ? Alignment.topRight
        : Alignment.topLeft;
    return SingleMotionBuilder(
      value: open ? 1 : 0,
      motion: open ? motion.standard : motion.standardExit,
      debugLabel: 'CoilCalendar.zoom',
      builder: (context, zoom, _) => SingleMotionBuilder(
        value: open ? 1 : 0,
        motion: open ? motion.fade : motion.fadeExit,
        debugLabel: 'CoilCalendar.zoomFade',
        builder: (context, fade, _) {
          final shown = fade.clamp(0.0, 1.0);
          return Stack(
            children: [
              IgnorePointer(
                ignoring: open,
                child: ExcludeFocus(
                  excluding: open,
                  child: ExcludeSemantics(
                    excluding: open,
                    child: Opacity(
                      opacity: 1 - shown,
                      child: Transform.scale(
                        scale: 1 - depth * zoom,
                        alignment: origin,
                        filterQuality: zoom == 0 ? null : FilterQuality.medium,
                        child: days,
                      ),
                    ),
                  ),
                ),
              ),
              if (open || shown > 0)
                Positioned.fill(
                  child: IgnorePointer(
                    ignoring: !open,
                    child: ExcludeFocus(
                      excluding: !open,
                      child: ExcludeSemantics(
                        excluding: !open,
                        child: Opacity(
                          opacity: shown,
                          child: Transform.scale(
                            scale: 1 + depth * (1 - zoom),
                            alignment: origin,
                            filterQuality: zoom == 1
                                ? null
                                : FilterQuality.medium,
                            child: Builder(builder: months),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}
