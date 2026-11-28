import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as timezone_data;
import 'package:timezone/timezone.dart' as timezone;

import '../domain/calendar_event.dart';
import '../domain/calendar_recurrence.dart';

enum CalendarReminderResult {
  none,
  scheduled,
  permissionDenied,
  unsupportedPlatform,
}

abstract interface class CalendarReminderScheduler {
  Future<CalendarReminderResult> synchronize(CalendarEvent event);

  Future<void> cancel(String eventUuid);
}

class LocalCalendarReminderScheduler implements CalendarReminderScheduler {
  static const _channelId = 'calendar_event_reminders';
  static const _channelName = 'Recordatorios del calendario';
  static const _maxScheduledOccurrences = 30;

  final FlutterLocalNotificationsPlugin _notifications =
      FlutterLocalNotificationsPlugin();
  Future<bool>? _initialization;

  @override
  Future<CalendarReminderResult> synchronize(CalendarEvent event) async {
    if (!await _ensureInitialized()) {
      return CalendarReminderResult.unsupportedPlatform;
    }

    await _cancelPendingFor(event.uuid);
    final reminderMinutes = event.reminderMinutesBefore;
    if (reminderMinutes == null) {
      return CalendarReminderResult.none;
    }

    final now = DateTime.now();
    final occurrences = _futureOccurrences(event, now)
        .where(
          (occurrence) => occurrence.startAt
              .subtract(Duration(minutes: reminderMinutes))
              .isAfter(now),
        )
        .take(_maxScheduledOccurrences)
        .toList(growable: false);
    if (occurrences.isEmpty) {
      return CalendarReminderResult.none;
    }
    if (!await _requestPermission()) {
      return CalendarReminderResult.permissionDenied;
    }

    for (final occurrence in occurrences) {
      final reminderAt = occurrence.startAt.subtract(
        Duration(minutes: reminderMinutes),
      );
      await _notifications.zonedSchedule(
        _notificationId(event.uuid, occurrence.startAt),
        event.title,
        event.location ?? event.description ?? 'El evento empieza pronto.',
        timezone.TZDateTime.from(reminderAt, timezone.local),
        const NotificationDetails(
          android: AndroidNotificationDetails(
            _channelId,
            _channelName,
            channelDescription: 'Avisos antes de tus eventos.',
            importance: Importance.high,
            priority: Priority.high,
          ),
          iOS: DarwinNotificationDetails(),
        ),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        payload: event.uuid,
      );
    }

    return CalendarReminderResult.scheduled;
  }

  @override
  Future<void> cancel(String eventUuid) async {
    if (await _ensureInitialized()) {
      await _cancelPendingFor(eventUuid);
    }
  }

  Future<bool> _ensureInitialized() {
    final initialization = _initialization;
    if (initialization != null) {
      return initialization;
    }
    final future = _initialize();
    _initialization = future;
    return future;
  }

  Future<bool> _initialize() async {
    if (kIsWeb ||
        (defaultTargetPlatform != TargetPlatform.android &&
            defaultTargetPlatform != TargetPlatform.iOS)) {
      return false;
    }

    timezone_data.initializeTimeZones();
    final localTimezone = await FlutterTimezone.getLocalTimezone();
    timezone.setLocalLocation(timezone.getLocation(localTimezone.identifier));

    await _notifications.initialize(
      const InitializationSettings(
        android: AndroidInitializationSettings('ic_calendar_notification'),
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        ),
      ),
    );
    return true;
  }

  Future<bool> _requestPermission() async {
    if (defaultTargetPlatform == TargetPlatform.android) {
      final granted = await _notifications
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >()
          ?.requestNotificationsPermission();
      return granted ?? true;
    }

    final granted = await _notifications
        .resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin
        >()
        ?.requestPermissions(alert: true, badge: true, sound: true);
    return granted ?? false;
  }

  Future<void> _cancelPendingFor(String eventUuid) async {
    final pending = await _notifications.pendingNotificationRequests();
    for (final request in pending.where(
      (request) => request.payload == eventUuid,
    )) {
      await _notifications.cancel(request.id);
    }
  }

  List<CalendarEventOccurrence> _futureOccurrences(
    CalendarEvent event,
    DateTime now,
  ) {
    if (event.recurrenceFrequency == CalendarRecurrence.noRepeat) {
      return CalendarRecurrence.occurrencesForEvent(
        event,
        rangeStart: event.startAt.toLocal(),
        rangeEnd: event.endAt.toLocal().add(const Duration(seconds: 1)),
      );
    }

    return CalendarRecurrence.occurrencesForEvent(
      event,
      rangeStart: now,
      rangeEnd: now.add(const Duration(days: 366)),
    );
  }

  int _notificationId(String uuid, DateTime occurrenceStart) {
    var hash = 0x811c9dc5;
    for (final unit
        in '$uuid:${occurrenceStart.toUtc().microsecondsSinceEpoch}'
            .codeUnits) {
      hash = ((hash ^ unit) * 0x01000193) & 0x7fffffff;
    }
    return hash;
  }
}
