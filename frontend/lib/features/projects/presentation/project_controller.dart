import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../calendar/data/calendar_reminder_scheduler.dart';
import '../../calendar/presentation/calendar_controller.dart';
import '../data/project_repository.dart';
import '../domain/project.dart';
import '../domain/project_task.dart';
import '../domain/project_task_rules.dart';
import '../../auth/presentation/session_controller.dart';

String generateProjectLocalUuid() {
  final randomPart = Random.secure().nextInt(1 << 32);
  return '${DateTime.now().microsecondsSinceEpoch}-$randomPart';
}

final projectRepositoryProvider = Provider<ProjectRepository>(
  (ref) =>
      ProjectRepository(ref.watch(sessionControllerProvider).requireUserId),
);

final projectsControllerProvider =
    StateNotifierProvider<ProjectsController, AsyncValue<List<Project>>>(
      (ref) => ProjectsController(
        ref.watch(projectRepositoryProvider),
        ref.watch(calendarReminderSchedulerProvider),
      ),
    );

final projectTasksControllerProvider =
    StateNotifierProvider.family<
      ProjectTasksController,
      AsyncValue<List<ProjectTask>>,
      String
    >((ref, projectUuid) {
      return ProjectTasksController(
        ref.watch(projectRepositoryProvider),
        ref.watch(calendarReminderSchedulerProvider),
        projectUuid,
      );
    });

class ProjectReminderSchedulingException implements Exception {
  const ProjectReminderSchedulingException(this.cause);

  final Object cause;

  @override
  String toString() => cause.toString();
}

class ProjectsController extends StateNotifier<AsyncValue<List<Project>>> {
  ProjectsController(this._repository, this._reminderScheduler)
    : super(const AsyncLoading()) {
    _loadProjects();
  }

  final ProjectRepository _repository;
  final CalendarReminderScheduler _reminderScheduler;

  Future<void> _loadProjects() async {
    state = await AsyncValue.guard(_repository.getProjects);
  }

  Future<List<Project>> getProjects() async {
    final projects = state.valueOrNull;
    return projects ?? _repository.getProjects();
  }

  Future<void> saveProject(Project project) async {
    await _repository.saveProject(project);
    await _loadProjects();
  }

  Future<void> deleteProject(String projectUuid) async {
    final eventUuids = await _repository.deleteProject(projectUuid);
    await _loadProjects();
    try {
      for (final eventUuid in eventUuids) {
        await _reminderScheduler.cancel(eventUuid);
      }
    } on Object catch (error, stackTrace) {
      Error.throwWithStackTrace(
        ProjectReminderSchedulingException(error),
        stackTrace,
      );
    }
  }
}

class ProjectTasksController
    extends StateNotifier<AsyncValue<List<ProjectTask>>> {
  ProjectTasksController(
    this._repository,
    this._reminderScheduler,
    this.projectUuid,
  ) : super(const AsyncLoading()) {
    _ready = _loadTasks();
  }

  final ProjectRepository _repository;
  final CalendarReminderScheduler _reminderScheduler;
  final String projectUuid;
  late final Future<void> _ready;

  Future<void> _loadTasks() async {
    state = await AsyncValue.guard(() => _repository.getTasks(projectUuid));
  }

  Future<List<ProjectTask>> getTasks() async {
    await _ready;
    final tasks = state.valueOrNull;
    if (tasks != null) {
      return tasks;
    }
    return _repository.getTasks(projectUuid);
  }

  Future<CalendarReminderResult?> saveTask(ProjectTask task) async {
    await _ready;
    final tasks = await getTasks();
    final validationError = ProjectTaskRules.validate(task, tasks);
    if (validationError != null) {
      throw StateError(validationError);
    }

    final existing = tasks.where((saved) => saved.uuid == task.uuid);
    final previousEventUuid = existing.isEmpty
        ? task.calendarEventUuid
        : existing.first.calendarEventUuid;
    final linkedEvent = await _repository.saveTask(task);
    final updatedTasks = [
      ...tasks.where((saved) => saved.uuid != task.uuid),
      task,
    ]..sort(_compareTasks);
    state = AsyncData(updatedTasks);

    try {
      if (linkedEvent != null) {
        return await _reminderScheduler.synchronize(linkedEvent);
      } else if (previousEventUuid != null) {
        await _reminderScheduler.cancel(previousEventUuid);
      }
      return null;
    } on Object catch (error, stackTrace) {
      Error.throwWithStackTrace(
        ProjectReminderSchedulingException(error),
        stackTrace,
      );
    }
  }

  Future<void> deleteTask(String taskUuid) async {
    await _ready;
    final eventUuids = await _repository.deleteTask(taskUuid);
    await _loadTasks();
    try {
      for (final eventUuid in eventUuids) {
        await _reminderScheduler.cancel(eventUuid);
      }
    } on Object catch (error, stackTrace) {
      Error.throwWithStackTrace(
        ProjectReminderSchedulingException(error),
        stackTrace,
      );
    }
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
