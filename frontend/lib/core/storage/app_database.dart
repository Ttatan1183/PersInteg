import 'dart:io';

import 'package:isar/isar.dart';
import 'package:path_provider/path_provider.dart';

import '../../features/calendar/domain/calendar_event.dart';
import '../../features/notes/domain/note_model.dart';
import '../../features/projects/domain/project.dart';
import '../../features/projects/domain/project_task.dart';

class AppDatabase {
  static final Map<String, Isar> _instances = {};
  static final Map<String, Future<Isar>> _opening = {};

  static Future<Isar> open(String userId) async {
    final normalizedUserId = userId.trim();
    if (normalizedUserId.isEmpty) {
      throw ArgumentError.value(userId, 'userId', 'Must not be empty.');
    }

    final instance = _instances[normalizedUserId];
    if (instance != null && instance.isOpen) {
      return instance;
    }

    final opening = _opening[normalizedUserId];
    if (opening != null) {
      return opening;
    }

    final future = _openDatabase(normalizedUserId);
    _opening[normalizedUserId] = future;
    try {
      final database = await future;
      _instances[normalizedUserId] = database;
      return database;
    } finally {
      if (identical(_opening[normalizedUserId], future)) {
        _opening.remove(normalizedUserId);
      }
    }
  }

  static Future<void> closeForUser(String userId) async {
    final database = await _databaseForUser(userId);
    if (database != null && database.isOpen) {
      await database.close();
    }
  }

  static Future<void> deleteForUser(String userId) async {
    final normalizedUserId = _normalizeUserId(userId);
    final database = await open(normalizedUserId);
    _instances.remove(normalizedUserId);
    await database.close(deleteFromDisk: true);

    final documents = await getApplicationDocumentsDirectory();
    final separator = Platform.pathSeparator;
    final attachmentsDirectory = Directory(
      '${documents.path}${separator}notes$separator$normalizedUserId',
    );
    if (await attachmentsDirectory.exists()) {
      await attachmentsDirectory.delete(recursive: true);
    }
  }

  static Future<Isar> _openDatabase(String userId) async {
    final directory = await getApplicationDocumentsDirectory();
    return Isar.open(
      [NoteSchema, CalendarEventSchema, ProjectSchema, ProjectTaskSchema],
      directory: directory.path,
      name: 'persinteg_$userId',
    );
  }

  static Future<Isar?> _databaseForUser(String userId) async {
    final normalizedUserId = _normalizeUserId(userId);
    final database = _instances.remove(normalizedUserId);
    if (database != null) {
      return database;
    }

    final opening = _opening[normalizedUserId];
    if (opening == null) {
      return null;
    }

    final openedDatabase = await opening;
    _instances.remove(normalizedUserId);
    return openedDatabase;
  }

  static String _normalizeUserId(String userId) {
    final normalizedUserId = userId.trim();
    if (normalizedUserId.isEmpty) {
      throw ArgumentError.value(userId, 'userId', 'Must not be empty.');
    }
    return normalizedUserId;
  }
}
