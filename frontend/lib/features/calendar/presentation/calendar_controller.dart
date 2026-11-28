import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/calendar_event_repository.dart';
import '../data/calendar_reminder_scheduler.dart';
import '../domain/calendar_event.dart';
import '../../auth/presentation/session_controller.dart';

final calendarEventRepositoryProvider = Provider<CalendarEventRepository>(
  (ref) => CalendarEventRepository(
    ref.watch(sessionControllerProvider).requireUserId,
  ),
);

final calendarReminderSchedulerProvider = Provider<CalendarReminderScheduler>(
  (ref) => LocalCalendarReminderScheduler(),
);

final calendarControllerProvider =
    StateNotifierProvider<CalendarController, AsyncValue<List<CalendarEvent>>>(
      (ref) => CalendarController(
        ref.watch(calendarEventRepositoryProvider),
        ref.watch(calendarReminderSchedulerProvider),
      ),
    );

class CalendarReminderSchedulingException implements Exception {
  final Object cause;

  const CalendarReminderSchedulingException(this.cause);

  @override
  String toString() => cause.toString();
}

class CalendarController
    extends StateNotifier<AsyncValue<List<CalendarEvent>>> {
  final CalendarEventRepository _repository;
  final CalendarReminderScheduler _reminderScheduler;

  CalendarController(this._repository, this._reminderScheduler)
    : super(const AsyncLoading()) {
    _loadEvents();
  }

  Future<void> _loadEvents() async {
    state = await AsyncValue.guard(_repository.getAllEvents);
  }

  Future<List<CalendarEvent>> getEvents() async {
    final currentEvents = state.valueOrNull;
    if (currentEvents != null) {
      return currentEvents;
    }
    return _repository.getAllEvents();
  }

  Future<CalendarReminderResult> saveEvent(CalendarEvent event) async {
    await _repository.saveEvent(event);
    final events = await getEvents();
    final updatedEvents = [
      ...events.where((savedEvent) => savedEvent.uuid != event.uuid),
      event,
    ]..sort((first, second) => first.startAt.compareTo(second.startAt));
    state = AsyncData(updatedEvents);
    try {
      return await _reminderScheduler.synchronize(event);
    } on Object catch (error, stackTrace) {
      Error.throwWithStackTrace(
        CalendarReminderSchedulingException(error),
        stackTrace,
      );
    }
  }

  Future<void> deleteEvent(String uuid) async {
    await _repository.deleteEvent(uuid);
    final events = await getEvents();
    state = AsyncData(
      events.where((event) => event.uuid != uuid).toList(growable: false),
    );
    await _reminderScheduler.cancel(uuid);
  }
}
