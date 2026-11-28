import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../notes/domain/note_model.dart';
import '../../../notes/presentation/notes_controller.dart';
import '../../domain/project.dart';
import '../../domain/project_progress.dart';
import '../../domain/project_task.dart';
import '../project_controller.dart';
import 'project_editor_dialog.dart';
import 'project_task_editor_screen.dart';

enum _ProjectTasksView { kanban, list }

class ProjectDetailScreen extends ConsumerStatefulWidget {
  const ProjectDetailScreen({super.key, required this.projectUuid});

  final String projectUuid;

  @override
  ConsumerState<ProjectDetailScreen> createState() =>
      _ProjectDetailScreenState();
}

class _ProjectDetailScreenState extends ConsumerState<ProjectDetailScreen> {
  _ProjectTasksView _view = _ProjectTasksView.kanban;

  @override
  Widget build(BuildContext context) {
    final projects = ref.watch(projectsControllerProvider);
    final tasks = ref.watch(projectTasksControllerProvider(widget.projectUuid));
    return projects.when(
      loading: () => _loadingScreen(),
      error: (error, stackTrace) => _errorScreen(error),
      data: (items) {
        final project = _project(items);
        if (project == null) {
          return _errorScreen(StateError('No se encontró el proyecto.'));
        }
        return _buildProject(project, tasks);
      },
    );
  }

  Widget _buildProject(
    Project project,
    AsyncValue<List<ProjectTask>> tasksState,
  ) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        title: Text(project.name, maxLines: 1, overflow: TextOverflow.ellipsis),
        actions: [
          IconButton(
            tooltip: 'Editar proyecto',
            onPressed: () => _editProject(project),
            icon: const Icon(Icons.edit_outlined),
          ),
          PopupMenuButton<String>(
            tooltip: 'Opciones del proyecto',
            onSelected: (action) {
              if (action == 'delete') {
                _deleteProject(project);
              }
            },
            itemBuilder: (context) => const [
              PopupMenuItem(value: 'delete', child: Text('Eliminar proyecto')),
            ],
          ),
        ],
      ),
      body: SafeArea(
        child: tasksState.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (error, stackTrace) => _errorScreen(error),
          data: (tasks) => Column(
            children: [
              _buildProjectSummary(project, tasks),
              _buildNotesSection(project),
              _buildViewSelector(),
              Expanded(
                child: _view == _ProjectTasksView.kanban
                    ? _buildKanban(tasks)
                    : _buildTaskList(tasks),
              ),
            ],
          ),
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'project-add-task-${project.uuid}',
        backgroundColor: Color(project.colorValue),
        foregroundColor: AppColors.background,
        onPressed: () => _openTaskEditor(project),
        icon: const Icon(Icons.add_task),
        label: const Text('Agregar tarea'),
      ),
    );
  }

  Widget _buildProjectSummary(Project project, List<ProjectTask> tasks) {
    final progress = ProjectProgress.calculate(tasks);
    final actionableTasks = ProjectProgress.leafTasks(tasks);
    final color = Color(project.colorValue);
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 8, 18, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Chip(
                avatar: Icon(
                  _categoryIcon(project.category),
                  size: 16,
                  color: color,
                ),
                label: Text(
                  ProjectCategory.label(
                    project.category,
                    customLabel: project.customCategory,
                  ),
                ),
                backgroundColor: color.withValues(alpha: 0.1),
                side: BorderSide(color: color.withValues(alpha: 0.25)),
              ),
              const Spacer(),
              Text(
                '${(progress * 100).round()}%',
                style: TextStyle(
                  color: color,
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          if (project.description != null) ...[
            const SizedBox(height: 4),
            Text(
              project.description!,
              style: const TextStyle(color: AppColors.textSecondary),
            ),
          ],
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 8,
              backgroundColor: AppColors.inputFill,
              color: color,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            '${actionableTasks.where((task) => task.status == ProjectTaskStatus.done).length} de ${actionableTasks.length} tareas completadas',
            style: const TextStyle(
              color: AppColors.textSecondary,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildNotesSection(Project project) {
    final notes = ref.watch(notesControllerProvider);
    final linkedNotes = notes
        .where((note) => project.relatedNoteUuids.contains(note.uuid))
        .toList(growable: false);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
      child: Card(
        color: AppColors.card,
        margin: EdgeInsets.zero,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
          child: Row(
            children: [
              const Icon(Icons.note_alt_outlined, color: AppColors.notes),
              const SizedBox(width: 8),
              Expanded(
                child: linkedNotes.isEmpty
                    ? const Text(
                        'Notas relacionadas',
                        style: TextStyle(color: AppColors.textSecondary),
                      )
                    : Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        children: [
                          for (final note in linkedNotes)
                            ActionChip(
                              label: Text(
                                note.title,
                                overflow: TextOverflow.ellipsis,
                              ),
                              onPressed: () =>
                                  context.push('/notas/editor', extra: note),
                            ),
                        ],
                      ),
              ),
              IconButton(
                tooltip: 'Vincular notas',
                onPressed: () => _manageRelatedNotes(project, notes),
                icon: const Icon(Icons.add_link, color: AppColors.notes),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildViewSelector() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
      child: SegmentedButton<_ProjectTasksView>(
        segments: const [
          ButtonSegment(
            value: _ProjectTasksView.kanban,
            icon: Icon(Icons.view_kanban_outlined),
            label: Text('Tablero'),
          ),
          ButtonSegment(
            value: _ProjectTasksView.list,
            icon: Icon(Icons.view_list_outlined),
            label: Text('Lista'),
          ),
        ],
        selected: {_view},
        showSelectedIcon: false,
        onSelectionChanged: (selection) =>
            setState(() => _view = selection.first),
      ),
    );
  }

  Widget _buildKanban(List<ProjectTask> tasks) {
    final subtaskCounts = _subtaskCounts(tasks);
    return ListView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 92),
      children: [
        for (final status in ProjectTaskStatus.values)
          _buildKanbanColumn(
            status,
            tasks.where((task) => task.status == status).toList(),
            subtaskCounts,
          ),
      ],
    );
  }

  Widget _buildKanbanColumn(
    String status,
    List<ProjectTask> statusTasks,
    Map<String, int> subtaskCounts,
  ) {
    return SizedBox(
      width: 280,
      child: Card(
        color: AppColors.card.withValues(alpha: 0.7),
        margin: const EdgeInsets.fromLTRB(4, 0, 8, 4),
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      ProjectTaskStatus.label(status),
                      style: const TextStyle(
                        color: AppColors.textPrimary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  CircleAvatar(
                    radius: 12,
                    backgroundColor: AppColors.projects.withValues(alpha: 0.15),
                    child: Text(
                      '${statusTasks.length}',
                      style: const TextStyle(
                        color: AppColors.projects,
                        fontSize: 11,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: statusTasks.isEmpty
                  ? Center(
                      child: Text(
                        'Sin tareas',
                        style: TextStyle(
                          color: AppColors.textSecondary.withValues(alpha: 0.8),
                        ),
                      ),
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
                      itemCount: statusTasks.length,
                      itemBuilder: (context, index) =>
                          _buildTaskCard(statusTasks[index], subtaskCounts),
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTaskList(List<ProjectTask> tasks) {
    if (tasks.isEmpty) {
      return _emptyTasks();
    }
    final subtaskCounts = _subtaskCounts(tasks);
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
      itemCount: tasks.length,
      separatorBuilder: (_, _) => const SizedBox(height: 8),
      itemBuilder: (context, index) {
        final task = tasks[index];
        return Padding(
          padding: EdgeInsets.only(left: task.parentTaskUuid == null ? 0 : 20),
          child: _buildTaskCard(task, subtaskCounts),
        );
      },
    );
  }

  Widget _buildTaskCard(ProjectTask task, Map<String, int> subtaskCounts) {
    final subtasks = subtaskCounts[task.uuid] ?? 0;
    final checklist = ProjectTaskChecklistItem.decodeList(task.checklistJson);
    final completedChecklist = checklist.where((item) => item.isDone).length;
    final dueDate = task.dueDate;
    final overdue =
        dueDate != null &&
        task.status != ProjectTaskStatus.done &&
        DateTime(dueDate.year, dueDate.month, dueDate.day).isBefore(
          DateTime.now().copyWith(
            hour: 0,
            minute: 0,
            second: 0,
            millisecond: 0,
          ),
        );
    return Card(
      color: AppColors.inputFill,
      margin: const EdgeInsets.only(bottom: 8),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => _openTaskEditor(_projectFromState()!, task: task),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 4, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      task.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppColors.textPrimary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  PopupMenuButton<String>(
                    tooltip: 'Opciones de tarea',
                    onSelected: (action) {
                      switch (action) {
                        case 'edit':
                          _openTaskEditor(_projectFromState()!, task: task);
                        case 'subtask':
                          _openTaskEditor(
                            _projectFromState()!,
                            parentTaskUuid: task.uuid,
                          );
                        case 'delete':
                          _deleteTask(task);
                      }
                    },
                    itemBuilder: (context) => const [
                      PopupMenuItem(value: 'edit', child: Text('Editar')),
                      PopupMenuItem(
                        value: 'subtask',
                        child: Text('Agregar subtarea'),
                      ),
                      PopupMenuItem(value: 'delete', child: Text('Eliminar')),
                    ],
                    child: const Padding(
                      padding: EdgeInsets.all(8),
                      child: Icon(
                        Icons.more_vert,
                        size: 18,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ),
                ],
              ),
              if (task.description != null) ...[
                const SizedBox(height: 4),
                Text(
                  task.description!,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 12,
                  ),
                ),
              ],
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 4,
                children: [
                  _smallLabel(
                    ProjectTaskPriority.label(task.priority),
                    color: _priorityColor(task.priority),
                  ),
                  if (dueDate != null)
                    _smallLabel(
                      'Vence ${_formatDate(dueDate)}',
                      color: overdue ? Colors.redAccent : AppColors.calendar,
                      icon: Icons.event,
                    ),
                  if (subtasks > 0)
                    _smallLabel(
                      '$subtasks subtareas',
                      icon: Icons.account_tree,
                    ),
                  if (checklist.isNotEmpty)
                    _smallLabel(
                      '$completedChecklist/${checklist.length} checklist',
                      icon: Icons.checklist,
                    ),
                  if (task.dependencyUuids.isNotEmpty)
                    _smallLabel(
                      '${task.dependencyUuids.length} dependencias',
                      icon: Icons.link,
                    ),
                ],
              ),
              const SizedBox(height: 6),
              Align(
                alignment: Alignment.centerRight,
                child: PopupMenuButton<String>(
                  tooltip: 'Cambiar estado',
                  onSelected: (status) => _changeStatus(task, status),
                  itemBuilder: (context) => [
                    for (final status in ProjectTaskStatus.values)
                      PopupMenuItem(
                        value: status,
                        child: Text(ProjectTaskStatus.label(status)),
                      ),
                  ],
                  child: Chip(
                    label: Text(ProjectTaskStatus.label(task.status)),
                    visualDensity: VisualDensity.compact,
                    backgroundColor: AppColors.projects.withValues(alpha: 0.1),
                    side: BorderSide(
                      color: AppColors.projects.withValues(alpha: 0.25),
                    ),
                    labelStyle: const TextStyle(
                      color: AppColors.projects,
                      fontSize: 11,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Map<String, int> _subtaskCounts(List<ProjectTask> tasks) {
    final counts = <String, int>{};
    for (final task in tasks) {
      final parentUuid = task.parentTaskUuid;
      if (parentUuid != null) {
        counts.update(parentUuid, (count) => count + 1, ifAbsent: () => 1);
      }
    }
    return counts;
  }

  Widget _smallLabel(String text, {Color? color, IconData? icon}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
      decoration: BoxDecoration(
        color: (color ?? AppColors.textSecondary).withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 12, color: color ?? AppColors.textSecondary),
            const SizedBox(width: 4),
          ],
          Text(
            text,
            style: TextStyle(
              color: color ?? AppColors.textSecondary,
              fontSize: 10,
            ),
          ),
        ],
      ),
    );
  }

  Widget _emptyTasks() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.task_alt, color: AppColors.projects, size: 40),
            const SizedBox(height: 10),
            const Text(
              'Este proyecto aún no tiene tareas.',
              style: TextStyle(color: AppColors.textPrimary),
            ),
            TextButton(
              onPressed: () => _openTaskEditor(_projectFromState()!),
              child: const Text('Agregar la primera tarea'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _loadingScreen() => const Scaffold(
    backgroundColor: AppColors.background,
    body: Center(child: CircularProgressIndicator()),
  );

  Widget _errorScreen(Object error) => Scaffold(
    backgroundColor: AppColors.background,
    appBar: AppBar(backgroundColor: AppColors.background),
    body: Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Text(
          'No se pudo abrir el proyecto: $error',
          textAlign: TextAlign.center,
          style: const TextStyle(color: AppColors.textSecondary),
        ),
      ),
    ),
  );

  Project? _project(List<Project> projects) {
    for (final project in projects) {
      if (project.uuid == widget.projectUuid) {
        return project;
      }
    }
    return null;
  }

  Project? _projectFromState() =>
      _project(ref.read(projectsControllerProvider).valueOrNull ?? const []);

  Future<void> _editProject(Project project) async {
    final updated = await showProjectEditorDialog(
      context,
      existingProject: project,
    );
    if (updated == null || !mounted) {
      return;
    }
    await ref.read(projectsControllerProvider.notifier).saveProject(updated);
  }

  Future<void> _deleteProject(Project project) async {
    final shouldDelete = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Eliminar proyecto'),
        content: Text(
          'Se eliminarán "${project.name}", sus tareas y sus avisos vinculados.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );
    if (shouldDelete != true || !mounted) {
      return;
    }
    try {
      await ref
          .read(projectsControllerProvider.notifier)
          .deleteProject(project.uuid);
      if (mounted) {
        context.pop();
      }
    } on ProjectReminderSchedulingException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'El proyecto se eliminó, pero no se pudo cancelar un aviso: $error',
            ),
          ),
        );
        context.pop();
      }
    } on Exception catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('No se pudo eliminar el proyecto: $error')),
        );
      }
    }
  }

  Future<void> _manageRelatedNotes(Project project, List<Note> notes) async {
    final selected = Set<String>.of(project.relatedNoteUuids);
    final queryController = TextEditingController();
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) {
          final query = queryController.text.trim().toLowerCase();
          final visibleNotes = notes
              .where(
                (note) => '${note.title} ${note.previewText}'
                    .toLowerCase()
                    .contains(query),
              )
              .toList(growable: false);
          return AlertDialog(
            title: const Text('Notas relacionadas'),
            content: SizedBox(
              width: 440,
              height: 420,
              child: Column(
                children: [
                  TextField(
                    controller: queryController,
                    decoration: const InputDecoration(
                      hintText: 'Buscar nota',
                      prefixIcon: Icon(Icons.search),
                    ),
                    onChanged: (_) => setDialogState(() {}),
                  ),
                  const SizedBox(height: 8),
                  Expanded(
                    child: visibleNotes.isEmpty
                        ? const Center(child: Text('No hay notas.'))
                        : ListView.builder(
                            itemCount: visibleNotes.length,
                            itemBuilder: (context, index) {
                              final note = visibleNotes[index];
                              return CheckboxListTile(
                                value: selected.contains(note.uuid),
                                title: Text(
                                  note.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                subtitle: Text(
                                  note.previewText,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                onChanged: (checked) {
                                  setDialogState(() {
                                    if (checked == true) {
                                      selected.add(note.uuid);
                                    } else {
                                      selected.remove(note.uuid);
                                    }
                                  });
                                },
                              );
                            },
                          ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: const Text('Cancelar'),
              ),
              FilledButton(
                onPressed: () async {
                  project.relatedNoteUuids = selected.toList();
                  await ref
                      .read(projectsControllerProvider.notifier)
                      .saveProject(project);
                  if (dialogContext.mounted) {
                    Navigator.pop(dialogContext);
                  }
                },
                child: const Text('Guardar'),
              ),
            ],
          );
        },
      ),
    );
    queryController.dispose();
  }

  Future<void> _openTaskEditor(
    Project project, {
    ProjectTask? task,
    String? parentTaskUuid,
  }) async {
    await context.push(
      '/proyectos/${project.uuid}/tarea',
      extra: ProjectTaskEditorArgs(task: task, parentTaskUuid: parentTaskUuid),
    );
  }

  Future<void> _changeStatus(ProjectTask task, String status) async {
    final updated = ProjectTask.create(
      uuid: task.uuid,
      projectUuid: task.projectUuid,
      title: task.title,
      description: task.description,
      status: status,
      priority: task.priority,
      estimatedMinutes: task.estimatedMinutes,
      dueDate: task.dueDate,
      reminderMinutesBefore: task.reminderMinutesBefore,
      dependencyUuids: task.dependencyUuids,
      checklistJson: task.checklistJson,
      parentTaskUuid: task.parentTaskUuid,
      calendarEventUuid: task.calendarEventUuid,
      createdAt: task.createdAt,
    )..id = task.id;
    try {
      await ref
          .read(projectTasksControllerProvider(widget.projectUuid).notifier)
          .saveTask(updated);
    } on Object catch (error) {
      if (mounted) {
        final message = error is StateError ? error.message : error;
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('$message')));
      }
    }
  }

  Future<void> _deleteTask(ProjectTask task) async {
    final shouldDelete = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Eliminar tarea'),
        content: Text(
          'Se eliminarán "${task.title}" y sus subtareas. Las dependencias relacionadas se actualizarán.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );
    if (shouldDelete != true || !mounted) {
      return;
    }
    try {
      await ref
          .read(projectTasksControllerProvider(widget.projectUuid).notifier)
          .deleteTask(task.uuid);
    } on ProjectReminderSchedulingException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'La tarea se eliminó, pero no se pudo cancelar un aviso: $error',
            ),
          ),
        );
      }
    } on Exception catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('No se pudo eliminar: $error')));
      }
    }
  }

  Color _priorityColor(String priority) => switch (priority) {
    ProjectTaskPriority.high => Colors.redAccent,
    ProjectTaskPriority.low => AppColors.textSecondary,
    _ => AppColors.calendar,
  };

  String _formatDate(DateTime value) =>
      '${value.day.toString().padLeft(2, '0')}/${value.month.toString().padLeft(2, '0')}/${value.year}';

  IconData _categoryIcon(String category) => switch (category) {
    ProjectCategory.software => Icons.code,
    ProjectCategory.university => Icons.school_outlined,
    ProjectCategory.longTerm => Icons.flag_outlined,
    ProjectCategory.personal => Icons.spa_outlined,
    _ => Icons.lightbulb_outline,
  };
}
