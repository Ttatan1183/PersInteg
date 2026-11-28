import 'package:isar/isar.dart';

import '../../../core/storage/app_database.dart';
import '../domain/calendar_event.dart';

class CalendarEventRepository {
  CalendarEventRepository(this.userId);

  final String userId;

  Future<Isar> get db => AppDatabase.open(userId);

  Future<List<CalendarEvent>> getAllEvents() async {
    final isar = await db;
    final events = await isar.calendarEvents.where().findAll();
    events.sort((first, second) => first.startAt.compareTo(second.startAt));
    return events;
  }

  Future<void> saveEvent(CalendarEvent event) async {
    final isar = await db;
    await isar.writeTxn(() async {
      await isar.calendarEvents.put(event);
    });
  }

  Future<void> deleteEvent(String uuid) async {
    final isar = await db;
    await isar.writeTxn(() async {
      await isar.calendarEvents.filter().uuidEqualTo(uuid).deleteAll();
    });
  }
}
