import 'calendar_event.dart';

class CalendarEventOccurrence {
  final CalendarEvent event;
  final DateTime startAt;
  final DateTime endAt;

  const CalendarEventOccurrence({
    required this.event,
    required this.startAt,
    required this.endAt,
  });
}

class CalendarRecurrence {
  static const noRepeat = 'none';
  static const daily = 'daily';
  static const weekly = 'weekly';
  static const monthly = 'monthly';
  static const custom = 'custom';

  static const days = 'days';
  static const weeks = 'weeks';
  static const months = 'months';

  static List<CalendarEventOccurrence> expand(
    Iterable<CalendarEvent> events, {
    required DateTime rangeStart,
    required DateTime rangeEnd,
  }) {
    return events
        .expand(
          (event) => occurrencesForEvent(
            event,
            rangeStart: rangeStart,
            rangeEnd: rangeEnd,
          ),
        )
        .toList()
      ..sort((first, second) => first.startAt.compareTo(second.startAt));
  }

  static List<CalendarEventOccurrence> occurrencesForEvent(
    CalendarEvent event, {
    required DateTime rangeStart,
    required DateTime rangeEnd,
  }) {
    final start = event.startAt.toLocal();
    final end = event.endAt.toLocal();
    final localRangeStart = rangeStart.toLocal();
    final localRangeEnd = rangeEnd.toLocal();
    if (!localRangeStart.isBefore(localRangeEnd)) {
      throw ArgumentError.value(
        rangeEnd,
        'rangeEnd',
        'Must be after rangeStart.',
      );
    }

    final duration = event.endAt.difference(event.startAt);
    if (event.recurrenceFrequency == noRepeat || event.recurrenceInterval < 1) {
      return _overlaps(start, duration, localRangeStart, localRangeEnd)
          ? [CalendarEventOccurrence(event: event, startAt: start, endAt: end)]
          : [];
    }

    final interval = event.recurrenceInterval;
    final unit = event.recurrenceFrequency == daily
        ? days
        : event.recurrenceFrequency == weekly
        ? weeks
        : event.recurrenceFrequency == monthly
        ? months
        : event.recurrenceUnit;
    final initialIndex = _initialIndex(start, localRangeStart, interval, unit);
    var occurrenceStart = _occurrenceAt(start, initialIndex, interval, unit);
    final occurrences = <CalendarEventOccurrence>[];

    for (var index = initialIndex; index < initialIndex + 1000; index++) {
      if (!occurrenceStart.isBefore(localRangeEnd)) {
        break;
      }
      if (_isAfterRecurrenceEnd(event.recurrenceUntil, occurrenceStart)) {
        break;
      }
      if (_overlaps(
        occurrenceStart,
        duration,
        localRangeStart,
        localRangeEnd,
      )) {
        occurrences.add(
          CalendarEventOccurrence(
            event: event,
            startAt: occurrenceStart,
            endAt: occurrenceStart.add(duration),
          ),
        );
      }
      occurrenceStart = _occurrenceAt(start, index + 1, interval, unit);
    }

    return occurrences;
  }

  static int _initialIndex(
    DateTime start,
    DateTime rangeStart,
    int interval,
    String unit,
  ) {
    final daysFromStart = _dateOnly(
      rangeStart,
    ).difference(_dateOnly(start)).inDays;
    if (unit == days) {
      return (daysFromStart ~/ interval - 1).clamp(0, 100000);
    }
    if (unit == weeks) {
      return (daysFromStart ~/ (7 * interval) - 1).clamp(0, 100000);
    }
    if (unit == months) {
      final monthsFromStart =
          (rangeStart.year - start.year) * 12 + rangeStart.month - start.month;
      return (monthsFromStart ~/ interval - 1).clamp(0, 100000);
    }
    return 0;
  }

  static DateTime _occurrenceAt(
    DateTime start,
    int index,
    int interval,
    String unit,
  ) {
    final offset = index * interval;
    if (unit == days) {
      return DateTime(
        start.year,
        start.month,
        start.day + offset,
        start.hour,
        start.minute,
        start.second,
      );
    }
    if (unit == weeks) {
      return DateTime(
        start.year,
        start.month,
        start.day + offset * 7,
        start.hour,
        start.minute,
        start.second,
      );
    }
    if (unit == months) {
      final targetMonth = DateTime(start.year, start.month + offset);
      final lastDay = DateTime(targetMonth.year, targetMonth.month + 1, 0).day;
      return DateTime(
        targetMonth.year,
        targetMonth.month,
        start.day.clamp(1, lastDay),
        start.hour,
        start.minute,
        start.second,
      );
    }
    throw ArgumentError.value(unit, 'unit', 'Unknown recurrence unit.');
  }

  static bool _isAfterRecurrenceEnd(DateTime? until, DateTime occurrence) {
    if (until == null) {
      return false;
    }
    final occurrenceDate = _dateOnly(occurrence);
    final untilDate = DateTime(until.year, until.month, until.day);
    return occurrenceDate.isAfter(untilDate);
  }

  static bool _overlaps(
    DateTime start,
    Duration duration,
    DateTime rangeStart,
    DateTime rangeEnd,
  ) => start.isBefore(rangeEnd) && start.add(duration).isAfter(rangeStart);

  static DateTime _dateOnly(DateTime value) =>
      DateTime(value.year, value.month, value.day);
}
