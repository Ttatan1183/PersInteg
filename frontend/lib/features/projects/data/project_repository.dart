import 'package:isar/isar.dart';

import '../../../core/storage/app_database.dart';
import '../../calendar/domain/calendar_event.dart';
import '../domain/project.dart';
import '../domain/project_task.dart';

class ProjectRepository {
  ProjectRepository(this.userId);

  final String userId;

  Future<Isar> get db => AppDatabase.open(userId);

  Future<List<Project>> getProjects() async {
    final isar = await db;
    final projects = await isar.projects.where().findAll();
    projects.sort(
      (first, second) => second.updatedAt.compareTo(first.updatedAt),
    );
    return projects;
  }

  Future<List<ProjectTask>> getTasks(String projectUuid) async {
    final isar = await db;
    final tasks = await isar.projectTasks
        .filter()
        .projectUuidEqualTo(projectUuid)
        .findAll();
    tasks.sort(_compareTasks);
    return tasks;
  }

  Future<void> saveProject(Project project) async {
    final isar = await db;
    project.updatedAt = DateTime.now().toUtc();
    await isar.writeTxn(() async {
      await isar.projects.put(project);
    });
  }

  Future<List<String>> deleteProject(String projectUuid) async {
    final isar = await db;
    final tasks = await isar.projectTasks
        .filter()
        .projectUuidEqualTo(projectUuid)
        .findAll();
    final taskUuids = tasks.map((task) => task.uuid).toSet();
    final events = await isar.calendarEvents.where().findAll();
    final linkedEvents = events
        .where((event) => taskUuids.contains(event.linkedTaskUuid))
        .toList(growable: false);

    await isar.writeTxn(() async {
      final project = await isar.projects
          .filter()
          .uuidEqualTo(projectUuid)
          .findFirst();
      if (project != null) {
        await isar.projects.delete(project.id);
      }
      await isar.projectTasks.deleteAll(
        tasks.map((task) => task.id).toList(growable: false),
      );
      await isar.calendarEvents.deleteAll(
        linkedEvents.map((event) => event.id).toList(growable: false),
      );
    });
    return linkedEvents.map((event) => event.uuid).toList(growable: false);
  }

  Future<CalendarEvent?> saveTask(ProjectTask task) async {
    final isar = await db;
    CalendarEvent? linkedEvent;
    final oldCalendarEventUuid = task.calendarEventUuid;

    await isar.writeTxn(() async {
      final existingTask = await isar.projectTasks
          .filter()
          .uuidEqualTo(task.uuid)
          .findFirst();
      final existingEventUuid =
          oldCalendarEventUuid ?? existingTask?.calendarEventUuid;

      if (task.dueDate == null) {
        task.calendarEventUuid = null;
        if (existingEventUuid != null) {
          final existingEvent = await isar.calendarEvents
              .filter()
              .uuidEqualTo(existingEventUuid)
              .findFirst();
          if (existingEvent != null) {
            await isar.calendarEvents.delete(existingEvent.id);
          }
        }
      } else {
        final eventUuid = existingEventUuid ?? 'project-task-${task.uuid}';
        final existingEvent = await isar.calendarEvents
            .filter()
            .uuidEqualTo(eventUuid)
            .findFirst();
        final dueDate = task.dueDate!;
        final startAt = DateTime(dueDate.year, dueDate.month, dueDate.day, 9);
        linkedEvent =
            CalendarEvent.create(
                uuid: eventUuid,
                title: task.title,
                description: task.description ?? 'Fecha límite de una tarea.',
                startAt: startAt,
                endAt: startAt.add(const Duration(minutes: 30)),
                reminderMinutesBefore: task.status == ProjectTaskStatus.done
                    ? null
                    : task.reminderMinutesBefore,
                isAllDay: true,
                linkedTaskUuid: task.uuid,
                createdAt: existingEvent?.createdAt ?? task.createdAt,
              )
              ..id = existingEvent?.id ?? Isar.autoIncrement
              ..updatedAt = DateTime.now().toUtc();
        task.calendarEventUuid = eventUuid;
        await isar.calendarEvents.put(linkedEvent!);
      }

      task.updatedAt = DateTime.now().toUtc();
      await isar.projectTasks.put(task);
    });

    return linkedEvent;
  }

  Future<List<String>> deleteTask(String taskUuid) async {
    final isar = await db;
    final task = await isar.projectTasks
        .filter()
        .uuidEqualTo(taskUuid)
        .findFirst();
    if (task == null) {
      return const [];
    }

    final projectTasks = await getTasks(task.projectUuid);
    final deletedUuids = <String>{taskUuid};
    var changed = true;
    while (changed) {
      changed = false;
      for (final candidate in projectTasks) {
        if (candidate.parentTaskUuid != null &&
            deletedUuids.contains(candidate.parentTaskUuid) &&
            deletedUuids.add(candidate.uuid)) {
          changed = true;
        }
      }
    }
    final deletedTasks = projectTasks
        .where((candidate) => deletedUuids.contains(candidate.uuid))
        .toList(growable: false);
    final events = await isar.calendarEvents.where().findAll();
    final linkedEvents = events
        .where((event) => deletedUuids.contains(event.linkedTaskUuid))
        .toList(growable: false);

    await isar.writeTxn(() async {
      final remainingTasks = projectTasks
          .where((candidate) => !deletedUuids.contains(candidate.uuid))
          .toList(growable: false);
      for (final remaining in remainingTasks) {
        var changedTask = false;
        if (deletedUuids.contains(remaining.parentTaskUuid)) {
          remaining.parentTaskUuid = null;
          changedTask = true;
        }
        final dependencyCount = remaining.dependencyUuids.length;
        remaining.dependencyUuids.removeWhere(deletedUuids.contains);
        if (remaining.dependencyUuids.length != dependencyCount) {
          changedTask = true;
        }
        if (changedTask) {
          remaining.updatedAt = DateTime.now().toUtc();
          await isar.projectTasks.put(remaining);
        }
      }
      await isar.projectTasks.deleteAll(
        deletedTasks.map((deleted) => deleted.id).toList(growable: false),
      );
      await isar.calendarEvents.deleteAll(
        linkedEvents.map((event) => event.id).toList(growable: false),
      );
    });

    return linkedEvents.map((event) => event.uuid).toList(growable: false);
  }

  int _compareTasks(ProjectTask first, ProjectTask second) {
    final firstDue = first.dueDate;
    final secondDue = second.dueDate;
    if (firstDue == null && secondDue != null) {
      return 1;
    }
    if (firstDue != null && secondDue == null) {
      return -1;
    }
    if (firstDue != null && secondDue != null) {
      final dueOrder = firstDue.compareTo(secondDue);
      if (dueOrder != 0) {
        return dueOrder;
      }
    }
    return second.updatedAt.compareTo(first.updatedAt);
  }
}
