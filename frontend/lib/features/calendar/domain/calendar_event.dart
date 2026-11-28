import 'package:isar/isar.dart';

part 'calendar_event.g.dart';

@collection
class CalendarEvent {
  Id id = Isar.autoIncrement;

  @Index(unique: true)
  late String uuid;

  late String title;
  String? description;
  String? location;
  List<String> guests = [];
  late DateTime startAt;
  late DateTime endAt;
  int? reminderMinutesBefore;
  bool isAllDay = false;
  @Index()
  String? linkedTaskUuid;
  String recurrenceFrequency = 'none';
  int recurrenceInterval = 1;
  String recurrenceUnit = 'days';
  DateTime? recurrenceUntil;
  late DateTime createdAt;
  late DateTime updatedAt;

  CalendarEvent();

  factory CalendarEvent.create({
    required String uuid,
    required String title,
    required DateTime startAt,
    required DateTime endAt,
    String? description,
    String? location,
    List<String> guests = const [],
    int? reminderMinutesBefore,
    bool isAllDay = false,
    String? linkedTaskUuid,
    String recurrenceFrequency = 'none',
    int recurrenceInterval = 1,
    String recurrenceUnit = 'days',
    DateTime? recurrenceUntil,
    DateTime? createdAt,
  }) {
    final now = createdAt ?? DateTime.now().toUtc();
    return CalendarEvent()
      ..uuid = uuid
      ..title = title.trim()
      ..description = _cleanOptionalText(description)
      ..location = _cleanOptionalText(location)
      ..guests = guests
          .map((guest) => guest.trim())
          .where((guest) => guest.isNotEmpty)
          .toSet()
          .toList()
      ..startAt = startAt.toUtc()
      ..endAt = endAt.toUtc()
      ..reminderMinutesBefore = reminderMinutesBefore
      ..isAllDay = isAllDay
      ..linkedTaskUuid = linkedTaskUuid
      ..recurrenceFrequency = recurrenceFrequency
      ..recurrenceInterval = recurrenceInterval
      ..recurrenceUnit = recurrenceUnit
      ..recurrenceUntil = recurrenceUntil == null
          ? null
          : DateTime.utc(
              recurrenceUntil.year,
              recurrenceUntil.month,
              recurrenceUntil.day,
            )
      ..createdAt = now
      ..updatedAt = now;
  }

  static String? _cleanOptionalText(String? value) {
    final cleaned = value?.trim();
    return cleaned == null || cleaned.isEmpty ? null : cleaned;
  }
}
