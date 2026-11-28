import 'package:flutter_test/flutter_test.dart';
import 'package:persinteg/features/projects/domain/project_progress.dart';
import 'package:persinteg/features/projects/domain/project_task.dart';
import 'package:persinteg/features/projects/domain/project_task_rules.dart';

void main() {
  ProjectTask task(
    String uuid, {
    String status = ProjectTaskStatus.todo,
    String? parentTaskUuid,
    List<String> dependencyUuids = const [],
  }) => ProjectTask.create(
    uuid: uuid,
    projectUuid: 'project',
    title: uuid,
    status: status,
    parentTaskUuid: parentTaskUuid,
    dependencyUuids: dependencyUuids,
  );

  group('ProjectTaskRules', () {
    test('rejects completing a task before its dependencies', () {
      final prerequisite = task('prerequisite');
      final candidate = task(
        'candidate',
        status: ProjectTaskStatus.done,
        dependencyUuids: ['prerequisite'],
      );

      expect(
        ProjectTaskRules.validate(candidate, [prerequisite]),
        ProjectTaskRules.incompleteDependencyError,
      );
    });

    test('rejects dependency cycles', () {
      final prerequisite = task('prerequisite', dependencyUuids: ['candidate']);
      final candidate = task('candidate', dependencyUuids: ['prerequisite']);

      expect(
        ProjectTaskRules.validate(candidate, [prerequisite]),
        ProjectTaskRules.dependencyCycleError,
      );
    });

    test('rejects a parent task nested beneath its descendant', () {
      final parent = task('parent');
      final child = task('child', parentTaskUuid: 'parent');
      final candidate = task('parent', parentTaskUuid: 'child');

      expect(
        ProjectTaskRules.validate(candidate, [parent, child]),
        ProjectTaskRules.parentCycleError,
      );
    });
  });

  group('ProjectProgress', () {
    test('counts only leaf tasks when subtasks are present', () {
      final tasks = [
        task('parent', status: ProjectTaskStatus.done),
        task('child', parentTaskUuid: 'parent', status: ProjectTaskStatus.done),
        task('independent'),
      ];

      expect(ProjectProgress.calculate(tasks), 0.5);
      expect(ProjectProgress.leafTasks(tasks).map((item) => item.uuid), [
        'child',
        'independent',
      ]);
    });

    test('returns zero for projects without tasks', () {
      expect(ProjectProgress.calculate([]), 0);
    });
  });
}
