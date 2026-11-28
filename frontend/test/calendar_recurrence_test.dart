import 'package:flutter_test/flutter_test.dart';
import 'package:persinteg/features/calendar/domain/calendar_event.dart';
import 'package:persinteg/features/calendar/domain/calendar_recurrence.dart';

void main() {
  test('expands daily repetitions through the inclusive end date', () {
    final event = CalendarEvent.create(
      uuid: 'daily-event',
      title: 'Medicamento',
      startAt: DateTime(2026, 5, 10, 9),
      endAt: DateTime(2026, 5, 10, 9, 15),
      recurrenceFrequency: CalendarRecurrence.daily,
      recurrenceUntil: DateTime(2026, 5, 12),
    );

    final occurrences = CalendarRecurrence.occurrencesForEvent(
      event,
      rangeStart: DateTime(2026, 5, 10),
      rangeEnd: DateTime(2026, 5, 15),
    );

    expect(occurrences.map((occurrence) => occurrence.startAt.day), [
      10,
      11,
      12,
    ]);
    expect(occurrences.map((occurrence) => occurrence.startAt.hour), [9, 9, 9]);
  });

  test('supports a custom interval measured in weeks', () {
    final event = CalendarEvent.create(
      uuid: 'custom-weekly-event',
      title: 'Seguimiento',
      startAt: DateTime(2026, 5, 4, 10),
      endAt: DateTime(2026, 5, 4, 11),
      recurrenceFrequency: CalendarRecurrence.custom,
      recurrenceInterval: 2,
      recurrenceUnit: CalendarRecurrence.weeks,
    );

    final occurrences = CalendarRecurrence.occurrencesForEvent(
      event,
      rangeStart: DateTime(2026, 5, 17),
      rangeEnd: DateTime(2026, 6, 3),
    );

    expect(occurrences.map((occurrence) => occurrence.startAt), [
      DateTime(2026, 5, 18, 10),
      DateTime(2026, 6, 1, 10),
    ]);
  });

  test('keeps monthly repetitions on the last valid day of each month', () {
    final event = CalendarEvent.create(
      uuid: 'monthly-event',
      title: 'Cierre',
      startAt: DateTime(2026, 1, 31, 16),
      endAt: DateTime(2026, 1, 31, 17),
      recurrenceFrequency: CalendarRecurrence.monthly,
    );

    final occurrences = CalendarRecurrence.occurrencesForEvent(
      event,
      rangeStart: DateTime(2026, 2, 1),
      rangeEnd: DateTime(2026, 4, 1),
    );

    expect(occurrences.map((occurrence) => occurrence.startAt), [
      DateTime(2026, 2, 28, 16),
      DateTime(2026, 3, 31, 16),
    ]);
  });
}
