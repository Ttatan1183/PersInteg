import '../domain/calendar_event.dart';
import '../domain/calendar_recurrence.dart';

class CalendarScheduling {
  static List<CalendarEvent> findConflicts(
    Iterable<CalendarEvent> events, {
    required DateTime startAt,
    required DateTime endAt,
    String? excludingUuid,
  }) {
    final startUtc = startAt.toUtc();
    final endUtc = endAt.toUtc();
    if (!startUtc.isBefore(endUtc)) {
      throw ArgumentError.value(endAt, 'endAt', 'Must be after startAt.');
    }

    final candidates = events
        .where((event) => event.uuid != excludingUuid)
        .toList(growable: false);
    final earliestStart = candidates.fold<DateTime>(startAt.toLocal(), (
      earliest,
      event,
    ) {
      final eventStart = startAt.toLocal().subtract(
        event.endAt.difference(event.startAt),
      );
      return eventStart.isBefore(earliest) ? eventStart : earliest;
    });
    final occurrences = CalendarRecurrence.expand(
      candidates,
      rangeStart: earliestStart,
      rangeEnd: endAt.toLocal(),
    );
    final conflictsByUuid = <String, CalendarEvent>{};
    for (final occurrence in occurrences) {
      if (occurrence.startAt.isBefore(endAt.toLocal()) &&
          occurrence.endAt.isAfter(startAt.toLocal())) {
        conflictsByUuid[occurrence.event.uuid] = occurrence.event;
      }
    }

    return conflictsByUuid.values.toList()
      ..sort((first, second) => first.startAt.compareTo(second.startAt));
  }

  static List<CalendarEvent> findEventConflicts(
    Iterable<CalendarEvent> events,
    CalendarEvent candidate,
  ) {
    final rangeStart = candidate.startAt.toLocal();
    final rangeEnd = rangeStart.add(const Duration(days: 366));
    final candidateOccurrences = CalendarRecurrence.occurrencesForEvent(
      candidate,
      rangeStart: rangeStart,
      rangeEnd: rangeEnd,
    );
    final conflictsByUuid = <String, CalendarEvent>{};
    for (final occurrence in candidateOccurrences) {
      for (final conflict in findConflicts(
        events,
        startAt: occurrence.startAt,
        endAt: occurrence.endAt,
        excludingUuid: candidate.uuid,
      )) {
        conflictsByUuid[conflict.uuid] = conflict;
      }
    }
    return conflictsByUuid.values.toList()
      ..sort((first, second) => first.startAt.compareTo(second.startAt));
  }

  static DateTime? suggestNextAvailableSlot(
    Iterable<CalendarEvent> events, {
    required DateTime desiredStart,
    required Duration duration,
    String? excludingUuid,
    CalendarEvent? recurrenceTemplate,
    Duration step = const Duration(minutes: 30),
    Duration searchLimit = const Duration(days: 14),
  }) {
    if (duration <= Duration.zero || step <= Duration.zero) {
      throw ArgumentError('Duration and step must be positive.');
    }

    final existingEvents = events.toList(growable: false);
    final attempts = searchLimit.inMinutes ~/ step.inMinutes;
    var candidate = desiredStart.toLocal();

    for (var attempt = 0; attempt <= attempts; attempt++) {
      final candidateEnd = candidate.add(duration);
      final hasConflict = recurrenceTemplate == null
          ? findConflicts(
              existingEvents,
              startAt: candidate,
              endAt: candidateEnd,
              excludingUuid: excludingUuid,
            ).isNotEmpty
          : findEventConflicts(
              existingEvents,
              _withStart(recurrenceTemplate, candidate, candidateEnd),
            ).isNotEmpty;
      if (!hasConflict) {
        return candidate;
      }
      candidate = candidate.add(step);
    }
    return null;
  }

  static CalendarEvent _withStart(
    CalendarEvent source,
    DateTime startAt,
    DateTime endAt,
  ) {
    return CalendarEvent()
      ..uuid = source.uuid
      ..title = source.title
      ..description = source.description
      ..location = source.location
      ..guests = List.of(source.guests)
      ..startAt = startAt.toUtc()
      ..endAt = endAt.toUtc()
      ..reminderMinutesBefore = source.reminderMinutesBefore
      ..recurrenceFrequency = source.recurrenceFrequency
      ..recurrenceInterval = source.recurrenceInterval
      ..recurrenceUnit = source.recurrenceUnit
      ..recurrenceUntil = source.recurrenceUntil
      ..createdAt = source.createdAt
      ..updatedAt = source.updatedAt;
  }
}
