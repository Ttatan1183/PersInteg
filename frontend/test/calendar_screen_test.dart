import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:persinteg/features/calendar/data/calendar_event_repository.dart';
import 'package:persinteg/features/calendar/data/calendar_reminder_scheduler.dart';
import 'package:persinteg/features/calendar/domain/calendar_event.dart';
import 'package:persinteg/features/calendar/presentation/calendar_controller.dart';
import 'package:persinteg/features/calendar/presentation/screens/calendar_event_editor_screen.dart';
import 'package:persinteg/features/calendar/presentation/screens/calendar_screen.dart';

class _MemoryCalendarEventRepository extends CalendarEventRepository {
  _MemoryCalendarEventRepository() : super('test-user');

  final List<CalendarEvent> events = [];

  @override
  Future<List<CalendarEvent>> getAllEvents() async => List.of(events);

  @override
  Future<void> saveEvent(CalendarEvent event) async {
    final index = events.indexWhere(
      (savedEvent) => savedEvent.uuid == event.uuid,
    );
    if (index == -1) {
      events.add(event);
    } else {
      events[index] = event;
    }
  }

  @override
  Future<void> deleteEvent(String uuid) async {
    events.removeWhere((event) => event.uuid == uuid);
  }
}

class _MemoryCalendarReminderScheduler implements CalendarReminderScheduler {
  @override
  Future<CalendarReminderResult> synchronize(CalendarEvent event) async =>
      CalendarReminderResult.none;

  @override
  Future<void> cancel(String eventUuid) async {}
}

void main() {
  testWidgets('creates and displays an event from the calendar', (
    tester,
  ) async {
    final repository = _MemoryCalendarEventRepository();
    final router = GoRouter(
      initialLocation: '/agenda',
      routes: [
        GoRoute(
          path: '/agenda',
          builder: (context, state) => const CalendarScreen(),
          routes: [
            GoRoute(
              path: 'evento',
              builder: (context, state) {
                final extra = state.extra;
                return CalendarEventEditorScreen(
                  existingEvent: extra is CalendarEvent ? extra : null,
                  initialDate: extra is DateTime ? extra : null,
                );
              },
            ),
          ],
        ),
      ],
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          calendarEventRepositoryProvider.overrideWithValue(repository),
          calendarReminderSchedulerProvider.overrideWithValue(
            _MemoryCalendarReminderScheduler(),
          ),
        ],
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Evento'));
    await tester.pumpAndSettle();
    expect(find.text('Nuevo evento'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField).first, 'Cita médica');
    await tester.tap(find.byTooltip('Guardar evento'));
    await tester.pumpAndSettle();

    expect(repository.events, hasLength(1));
    expect(repository.events.single.title, 'Cita médica');
    expect(find.text('Cita médica'), findsOneWidget);

    for (final view in ['Día', 'Semana', 'Mes', 'Agenda']) {
      final viewFinder = find.text(view);
      await tester.ensureVisible(viewFinder);
      await tester.tap(viewFinder);
      await tester.pumpAndSettle();
      expect(find.text('Cita médica'), findsOneWidget);
      expect(tester.takeException(), isNull);
    }
  });
}
