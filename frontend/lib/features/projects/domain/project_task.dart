import 'dart:convert';

import 'package:isar/isar.dart';

part 'project_task.g.dart';

class ProjectTaskStatus {
  static const todo = 'todo';
  static const inProgress = 'in_progress';
  static const done = 'done';

  static const values = [todo, inProgress, done];

  static String label(String value) => switch (value) {
    todo => 'Por hacer',
    inProgress => 'En progreso',
    done => 'Hecho',
    _ => value,
  };
}

class ProjectTaskPriority {
  static const low = 'low';
  static const normal = 'normal';
  static const high = 'high';

  static const values = [low, normal, high];

  static String label(String value) => switch (value) {
    low => 'Baja',
    normal => 'Media',
    high => 'Alta',
    _ => value,
  };
}

class ProjectTaskChecklistItem {
  const ProjectTaskChecklistItem({required this.text, this.isDone = false});

  final String text;
  final bool isDone;

  Map<String, Object> toJson() => {'text': text, 'isDone': isDone};

  factory ProjectTaskChecklistItem.fromJson(Map<String, dynamic> json) {
    final text = json['text'];
    final isDone = json['isDone'];
    if (text is! String || isDone is! bool) {
      throw const FormatException('El elemento de checklist no es válido.');
    }
    return ProjectTaskChecklistItem(text: text, isDone: isDone);
  }

  static List<ProjectTaskChecklistItem> decodeList(String source) {
    final decoded = jsonDecode(source);
    if (decoded is! List) {
      throw const FormatException('La checklist de la tarea no es válida.');
    }
    return decoded.map((item) {
      if (item is! Map<String, dynamic>) {
        throw const FormatException('El elemento de checklist no es válido.');
      }
      return ProjectTaskChecklistItem.fromJson(item);
    }).toList();
  }

  static String encodeList(List<ProjectTaskChecklistItem> items) =>
      jsonEncode(items.map((item) => item.toJson()).toList());
}

@collection
class ProjectTask {
  Id id = Isar.autoIncrement;

  @Index(unique: true)
  late String uuid;

  @Index()
  late String projectUuid;

  @Index()
  String? parentTaskUuid;

  late String title;
  String? description;
  String status = ProjectTaskStatus.todo;
  String priority = ProjectTaskPriority.normal;
  int? estimatedMinutes;
  DateTime? dueDate;
  int? reminderMinutesBefore = 60;
  List<String> dependencyUuids = [];
  String checklistJson = '[]';
  String? calendarEventUuid;
  late DateTime createdAt;
  late DateTime updatedAt;

  ProjectTask();

  factory ProjectTask.create({
    required String uuid,
    required String projectUuid,
    required String title,
    String? description,
    String status = ProjectTaskStatus.todo,
    String priority = ProjectTaskPriority.normal,
    int? estimatedMinutes,
    DateTime? dueDate,
    int? reminderMinutesBefore = 60,
    List<String> dependencyUuids = const [],
    String checklistJson = '[]',
    String? parentTaskUuid,
    String? calendarEventUuid,
    DateTime? createdAt,
  }) {
    final now = createdAt ?? DateTime.now().toUtc();
    return ProjectTask()
      ..uuid = uuid
      ..projectUuid = projectUuid
      ..parentTaskUuid = parentTaskUuid
      ..title = title.trim()
      ..description = _cleanOptionalText(description)
      ..status = status
      ..priority = priority
      ..estimatedMinutes = estimatedMinutes
      ..dueDate = dueDate == null
          ? null
          : DateTime.utc(dueDate.year, dueDate.month, dueDate.day)
      ..reminderMinutesBefore = reminderMinutesBefore
      ..dependencyUuids = List.of(dependencyUuids)
      ..checklistJson = checklistJson
      ..calendarEventUuid = calendarEventUuid
      ..createdAt = now
      ..updatedAt = now;
  }

  static String? _cleanOptionalText(String? value) {
    final cleaned = value?.trim();
    return cleaned == null || cleaned.isEmpty ? null : cleaned;
  }
}
