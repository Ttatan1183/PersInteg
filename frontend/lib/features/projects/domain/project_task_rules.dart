import 'project_task.dart';

class ProjectTaskRules {
  static const dependencyError =
      'La tarea depende de una tarea inexistente o de otro proyecto.';
  static const dependencyCycleError =
      'Las dependencias no pueden formar un ciclo.';
  static const parentCycleError =
      'La jerarquía de subtareas no puede formar un ciclo.';
  static const incompleteDependencyError =
      'Completa primero las tareas de las que depende esta tarea.';

  static String? validate(ProjectTask candidate, Iterable<ProjectTask> tasks) {
    final byUuid = {for (final task in tasks) task.uuid: task};
    final dependencyUuids = candidate.dependencyUuids.toSet();
    if (dependencyUuids.contains(candidate.uuid)) {
      return dependencyCycleError;
    }

    for (final dependencyUuid in dependencyUuids) {
      final dependency = byUuid[dependencyUuid];
      if (dependency == null ||
          dependency.projectUuid != candidate.projectUuid) {
        return dependencyError;
      }
      if (_dependsOn(dependency, candidate.uuid, byUuid, {})) {
        return dependencyCycleError;
      }
    }

    final parentUuid = candidate.parentTaskUuid;
    if (parentUuid != null) {
      final parent = byUuid[parentUuid];
      if (parent == null || parent.projectUuid != candidate.projectUuid) {
        return dependencyError;
      }
      if (parentUuid == candidate.uuid ||
          _hasAncestor(parent, candidate.uuid, byUuid, {})) {
        return parentCycleError;
      }
    }

    if (candidate.status == ProjectTaskStatus.done) {
      for (final dependencyUuid in dependencyUuids) {
        if (byUuid[dependencyUuid]?.status != ProjectTaskStatus.done) {
          return incompleteDependencyError;
        }
      }
    }

    return null;
  }

  static bool _dependsOn(
    ProjectTask task,
    String targetUuid,
    Map<String, ProjectTask> byUuid,
    Set<String> visited,
  ) {
    if (!visited.add(task.uuid)) {
      return false;
    }
    if (task.dependencyUuids.contains(targetUuid)) {
      return true;
    }
    return task.dependencyUuids.any((uuid) {
      final dependency = byUuid[uuid];
      return dependency != null &&
          _dependsOn(dependency, targetUuid, byUuid, visited);
    });
  }

  static bool _hasAncestor(
    ProjectTask task,
    String targetUuid,
    Map<String, ProjectTask> byUuid,
    Set<String> visited,
  ) {
    if (!visited.add(task.uuid)) {
      return false;
    }
    final parentUuid = task.parentTaskUuid;
    if (parentUuid == targetUuid) {
      return true;
    }
    final parent = parentUuid == null ? null : byUuid[parentUuid];
    return parent != null && _hasAncestor(parent, targetUuid, byUuid, visited);
  }
}
