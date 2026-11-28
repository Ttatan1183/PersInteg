import 'project_task.dart';

class ProjectProgress {
  static double calculate(Iterable<ProjectTask> tasks) {
    final actionableTasks = leafTasks(tasks);
    if (actionableTasks.isEmpty) {
      return 0;
    }

    final completed = actionableTasks
        .where((task) => task.status == ProjectTaskStatus.done)
        .length;
    return completed / actionableTasks.length;
  }

  static List<ProjectTask> leafTasks(Iterable<ProjectTask> tasks) {
    final projectTasks = tasks.toList(growable: false);
    final parentUuids = projectTasks
        .map((task) => task.parentTaskUuid)
        .whereType<String>()
        .toSet();
    return projectTasks
        .where((task) => !parentUuids.contains(task.uuid))
        .toList(growable: false);
  }
}
