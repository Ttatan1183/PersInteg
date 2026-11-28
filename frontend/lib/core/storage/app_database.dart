import 'package:isar/isar.dart';
import 'package:path_provider/path_provider.dart';

import '../../features/calendar/domain/calendar_event.dart';
import '../../features/notes/domain/note_model.dart';
import '../../features/projects/domain/project.dart';
import '../../features/projects/domain/project_task.dart';

class AppDatabase {
  static Isar? _instance;
  static Future<Isar>? _opening;

  static Future<Isar> open() async {
    final instance = _instance;
    if (instance != null && instance.isOpen) {
      return instance;
    }

    final opening = _opening;
    if (opening != null) {
      return opening;
    }

    final future = _openDatabase();
    _opening = future;
    try {
      final database = await future;
      _instance = database;
      return database;
    } finally {
      _opening = null;
    }
  }

  static Future<Isar> _openDatabase() async {
    final directory = await getApplicationDocumentsDirectory();
    return Isar.open([
      NoteSchema,
      CalendarEventSchema,
      ProjectSchema,
      ProjectTaskSchema,
    ], directory: directory.path);
  }
}
