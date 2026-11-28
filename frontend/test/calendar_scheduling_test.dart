import 'package:flutter_test/flutter_test.dart';
import 'package:persinteg/features/calendar/data/calendar_scheduling.dart';
import 'package:persinteg/features/calendar/domain/calendar_event.dart';
import 'package:persinteg/features/calendar/domain/calendar_recurrence.dart';

void main() {
  final existingEvent = CalendarEvent.create(
    uuid: 'existing',
    title: 'Reunión',
    startAt: DateTime(2026, 5, 10, 9),
    endAt: DateTime(2026, 5, 10, 10),
  );

  test('detects partial overlaps but allows events that only touch', () {
    final conflicts = CalendarScheduling.findConflicts(
      [existingEvent],
      startAt: DateTime(2026, 5, 10, 9, 30),
      endAt: DateTime(2026, 5, 10, 10, 30),
    );
    final adjacent = CalendarScheduling.findConflicts(
      [existingEvent],
      startAt: DateTime(2026, 5, 10, 10),
      endAt: DateTime(2026, 5, 10, 11),
    );

    expect(conflicts, [existingEvent]);
    expect(adjacent, isEmpty);
  });

  test('suggests the next free 30-minute slot while editing an event', () {
    final suggestion = CalendarScheduling.suggestNextAvailableSlot(
      [existingEvent],
      desiredStart: DateTime(2026, 5, 10, 9, 30),
      duration: const Duration(hours: 1),
      excludingUuid: 'another-event',
    );

    expect(suggestion, DateTime(2026, 5, 10, 10));
  });

  test('does not report the event being edited as a conflict', () {
    final conflicts = CalendarScheduling.findConflicts(
      [existingEvent],
      startAt: DateTime(2026, 5, 10, 9),
      endAt: DateTime(2026, 5, 10, 10),
      excludingUuid: existingEvent.uuid,
    );

    expect(conflicts, isEmpty);
  });

  test('detects a conflict with a recurring event occurrence', () {
    final recurringEvent = CalendarEvent.create(
      uuid: 'daily-series',
      title: 'Rutina',
      startAt: DateTime(2026, 5, 10, 9),
      endAt: DateTime(2026, 5, 10, 10),
      recurrenceFrequency: CalendarRecurrence.daily,
    );

    final conflicts = CalendarScheduling.findConflicts(
      [recurringEvent],
      startAt: DateTime(2026, 5, 11, 9, 30),
      endAt: DateTime(2026, 5, 11, 10, 30),
    );

    expect(conflicts, [recurringEvent]);
  });
}
