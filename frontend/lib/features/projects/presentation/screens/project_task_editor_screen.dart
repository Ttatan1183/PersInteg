import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../calendar/data/calendar_reminder_scheduler.dart';
import '../../domain/project_task.dart';
import '../project_controller.dart';

class ProjectTaskEditorArgs {
  const ProjectTaskEditorArgs({this.task, this.parentTaskUuid});

  final ProjectTask? task;
  final String? parentTaskUuid;
}

class ProjectTaskEditorScreen extends ConsumerStatefulWidget {
  const ProjectTaskEditorScreen({
    super.key,
    required this.projectUuid,
    this.args = const ProjectTaskEditorArgs(),
  });

  final String projectUuid;
  final ProjectTaskEditorArgs args;

  @override
  ConsumerState<ProjectTaskEditorScreen> createState() =>
      _ProjectTaskEditorScreenState();
}

class _ProjectTaskEditorScreenState
    extends ConsumerState<ProjectTaskEditorScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _titleController;
  late final TextEditingController _descriptionController;
  late final TextEditingController _effortController;
  late final TextEditingController _checklistInputController;
  late String _status;
  late String _priority;
  DateTime? _dueDate;
  int? _reminderMinutesBefore;
  String? _parentTaskUuid;
  late Set<String> _dependencyUuids;
  late List<ProjectTaskChecklistItem> _checklistItems;
  bool _isSaving = false;

  ProjectTask? get _existingTask => widget.args.task;

  @override
  void initState() {
    super.initState();
    final task = _existingTask;
    _titleController = TextEditingController(text: task?.title ?? '');
    _descriptionController = TextEditingController(
      text: task?.description ?? '',
    );
    _effortController = TextEditingController(
      text: task?.estimatedMinutes?.toString() ?? '',
    );
    _checklistInputController = TextEditingController();
    _status = task?.status ?? ProjectTaskStatus.todo;
    _priority = task?.priority ?? ProjectTaskPriority.normal;
    final dueDate = task?.dueDate;
    _dueDate = dueDate == null
        ? null
        : DateTime(dueDate.year, dueDate.month, dueDate.day);
    _reminderMinutesBefore = dueDate == null
        ? null
        : task?.reminderMinutesBefore ?? 60;
    _parentTaskUuid = task?.parentTaskUuid ?? widget.args.parentTaskUuid;
    _dependencyUuids = Set.of(task?.dependencyUuids ?? const []);
    _checklistItems = ProjectTaskChecklistItem.decodeList(
      task?.checklistJson ?? '[]',
    );
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    _effortController.dispose();
    _checklistInputController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tasks = ref.watch(projectTasksControllerProvider(widget.projectUuid));
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        title: Text(_existingTask == null ? 'Nueva tarea' : 'Editar tarea'),
        actions: [
          IconButton(
            tooltip: 'Guardar tarea',
            onPressed: _isSaving ? null : _saveTask,
            icon: const Icon(Icons.check, color: AppColors.projects),
          ),
        ],
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
          children: [
            TextFormField(
              controller: _titleController,
              autofocus: _existingTask == null,
              maxLength: 120,
              decoration: const InputDecoration(
                labelText: 'Tarea',
                prefixIcon: Icon(Icons.task_alt),
              ),
              validator: (value) => value?.trim().isEmpty == true
                  ? 'Escribe un nombre para la tarea.'
                  : null,
            ),
            const SizedBox(height: 8),
            TextFormField(
              controller: _descriptionController,
              maxLines: 3,
              maxLength: 600,
              decoration: const InputDecoration(
                labelText: 'Descripción',
                alignLabelWithHint: true,
              ),
            ),
            const SizedBox(height: 8),
            tasks.when(
              loading: () => const LinearProgressIndicator(),
              error: (error, stackTrace) => Text(
                'No se pudieron cargar las tareas: $error',
                style: const TextStyle(color: Colors.redAccent),
              ),
              data: (items) => _buildHierarchyFields(items),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: DropdownButtonFormField<String>(
                    initialValue: _status,
                    decoration: const InputDecoration(labelText: 'Estado'),
                    items: [
                      for (final value in ProjectTaskStatus.values)
                        DropdownMenuItem(
                          value: value,
                          child: Text(ProjectTaskStatus.label(value)),
                        ),
                    ],
                    onChanged: (value) {
                      if (value != null) {
                        setState(() => _status = value);
                      }
                    },
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: DropdownButtonFormField<String>(
                    initialValue: _priority,
                    decoration: const InputDecoration(labelText: 'Prioridad'),
                    items: [
                      for (final value in ProjectTaskPriority.values)
                        DropdownMenuItem(
                          value: value,
                          child: Text(ProjectTaskPriority.label(value)),
                        ),
                    ],
                    onChanged: (value) {
                      if (value != null) {
                        setState(() => _priority = value);
                      }
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _effortController,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Esfuerzo estimado',
                suffixText: 'minutos',
              ),
              validator: (value) {
                final text = value?.trim() ?? '';
                if (text.isEmpty) {
                  return null;
                }
                final minutes = int.tryParse(text);
                return minutes == null || minutes < 1
                    ? 'Usa una cantidad de minutos mayor que cero.'
                    : null;
              },
            ),
            const SizedBox(height: 12),
            _buildDueDate(),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: _chooseDependencies,
              icon: const Icon(Icons.link),
              label: Text(
                _dependencyUuids.isEmpty
                    ? 'Agregar dependencias'
                    : '${_dependencyUuids.length} dependencia(s)',
              ),
            ),
            const SizedBox(height: 20),
            _buildChecklist(),
            const SizedBox(height: 24),
            FilledButton.icon(
              onPressed: _isSaving ? null : _saveTask,
              icon: const Icon(Icons.save_outlined),
              label: const Text('Guardar tarea'),
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.projects,
                foregroundColor: AppColors.background,
                padding: const EdgeInsets.symmetric(vertical: 14),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHierarchyFields(List<ProjectTask> tasks) {
    final availableTasks = tasks
        .where((task) => task.uuid != _existingTask?.uuid)
        .toList(growable: false);
    return Column(
      children: [
        DropdownButtonFormField<String?>(
          initialValue: _parentTaskUuid,
          decoration: const InputDecoration(
            labelText: 'Tarea principal',
            prefixIcon: Icon(Icons.account_tree_outlined),
          ),
          items: [
            const DropdownMenuItem<String?>(
              value: null,
              child: Text('Ninguna (tarea principal)'),
            ),
            for (final task in availableTasks)
              DropdownMenuItem<String?>(
                value: task.uuid,
                child: Text(task.title, overflow: TextOverflow.ellipsis),
              ),
          ],
          onChanged: (value) => setState(() => _parentTaskUuid = value),
        ),
        const SizedBox(height: 8),
        Align(
          alignment: Alignment.centerLeft,
          child: Wrap(
            spacing: 6,
            children: [
              for (final uuid in _dependencyUuids)
                InputChip(
                  label: Text(_taskTitle(uuid, tasks)),
                  onDeleted: () =>
                      setState(() => _dependencyUuids.remove(uuid)),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildDueDate() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 12),
          leading: const Icon(Icons.event, color: AppColors.calendar),
          title: const Text('Fecha límite'),
          subtitle: Text(
            _dueDate == null ? 'Sin fecha' : _formatDate(_dueDate!),
          ),
          trailing: _dueDate == null
              ? const Icon(Icons.calendar_today_outlined)
              : IconButton(
                  tooltip: 'Quitar fecha límite',
                  onPressed: () => setState(() {
                    _dueDate = null;
                    _reminderMinutesBefore = null;
                  }),
                  icon: const Icon(Icons.close),
                ),
          onTap: _selectDueDate,
        ),
        if (_dueDate != null)
          DropdownButtonFormField<int?>(
            initialValue: _reminderMinutesBefore,
            decoration: const InputDecoration(
              labelText: 'Aviso en la fecha límite',
              prefixIcon: Icon(Icons.notifications_none),
            ),
            items: const [
              DropdownMenuItem<int?>(value: null, child: Text('Sin aviso')),
              DropdownMenuItem<int?>(value: 15, child: Text('15 min antes')),
              DropdownMenuItem<int?>(value: 30, child: Text('30 min antes')),
              DropdownMenuItem<int?>(value: 60, child: Text('1 hora antes')),
              DropdownMenuItem<int?>(value: 1440, child: Text('1 día antes')),
            ],
            onChanged: (value) =>
                setState(() => _reminderMinutesBefore = value),
          ),
      ],
    );
  }

  Widget _buildChecklist() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Checklist', style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _checklistInputController,
                textInputAction: TextInputAction.done,
                decoration: const InputDecoration(
                  hintText: 'Agregar un paso',
                  isDense: true,
                ),
                onSubmitted: (_) => _addChecklistItem(),
              ),
            ),
            IconButton(
              tooltip: 'Agregar paso',
              onPressed: _addChecklistItem,
              icon: const Icon(Icons.add_circle_outline),
            ),
          ],
        ),
        for (var index = 0; index < _checklistItems.length; index++)
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            value: _checklistItems[index].isDone,
            title: Text(_checklistItems[index].text),
            controlAffinity: ListTileControlAffinity.leading,
            onChanged: (isDone) {
              setState(() {
                _checklistItems[index] = ProjectTaskChecklistItem(
                  text: _checklistItems[index].text,
                  isDone: isDone ?? false,
                );
              });
            },
            secondary: IconButton(
              tooltip: 'Eliminar paso',
              onPressed: () => setState(() => _checklistItems.removeAt(index)),
              icon: const Icon(Icons.close, size: 18),
            ),
          ),
      ],
    );
  }

  Future<void> _selectDueDate() async {
    final today = DateTime.now();
    final selected = await showDatePicker(
      context: context,
      initialDate: _dueDate ?? today,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (selected != null && mounted) {
      setState(() {
        _dueDate = DateTime(selected.year, selected.month, selected.day);
        _reminderMinutesBefore ??= 60;
      });
    }
  }

  Future<void> _chooseDependencies() async {
    final tasks = await ref
        .read(projectTasksControllerProvider(widget.projectUuid).notifier)
        .getTasks();
    if (!mounted) {
      return;
    }
    final selected = Set<String>.of(_dependencyUuids);
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Dependencias'),
          content: SizedBox(
            width: 420,
            child:
                tasks.where((task) => task.uuid != _existingTask?.uuid).isEmpty
                ? const Text('Agrega otra tarea para crear una dependencia.')
                : ListView(
                    shrinkWrap: true,
                    children: [
                      for (final task in tasks)
                        if (task.uuid != _existingTask?.uuid)
                          CheckboxListTile(
                            value: selected.contains(task.uuid),
                            title: Text(task.title),
                            subtitle: Text(
                              ProjectTaskStatus.label(task.status),
                            ),
                            onChanged: (checked) {
                              setDialogState(() {
                                if (checked == true) {
                                  selected.add(task.uuid);
                                } else {
                                  selected.remove(task.uuid);
                                }
                              });
                            },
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
              onPressed: () {
                setState(() => _dependencyUuids = selected);
                Navigator.pop(dialogContext);
              },
              child: const Text('Aplicar'),
            ),
          ],
        ),
      ),
    );
  }

  void _addChecklistItem() {
    final text = _checklistInputController.text.trim();
    if (text.isEmpty) {
      return;
    }
    setState(() {
      _checklistItems.add(ProjectTaskChecklistItem(text: text));
      _checklistInputController.clear();
    });
  }

  String _taskTitle(String uuid, List<ProjectTask> tasks) =>
      tasks.where((task) => task.uuid == uuid).firstOrNull?.title ?? uuid;

  Future<void> _saveTask() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }
    final existing = _existingTask;
    final now = DateTime.now().toUtc();
    final task = ProjectTask.create(
      uuid: existing?.uuid ?? generateProjectLocalUuid(),
      projectUuid: widget.projectUuid,
      title: _titleController.text,
      description: _descriptionController.text,
      status: _status,
      priority: _priority,
      estimatedMinutes: int.tryParse(_effortController.text.trim()),
      dueDate: _dueDate,
      reminderMinutesBefore: _dueDate == null ? null : _reminderMinutesBefore,
      dependencyUuids: _dependencyUuids.toList(),
      checklistJson: ProjectTaskChecklistItem.encodeList(_checklistItems),
      parentTaskUuid: _parentTaskUuid,
      calendarEventUuid: existing?.calendarEventUuid,
      createdAt: existing?.createdAt ?? now,
    )..id = existing?.id ?? ProjectTask().id;

    setState(() => _isSaving = true);
    try {
      final result = await ref
          .read(projectTasksControllerProvider(widget.projectUuid).notifier)
          .saveTask(task);
      if (!mounted) {
        return;
      }
      final message = switch (result) {
        CalendarReminderResult.scheduled => 'Tarea y aviso guardados.',
        CalendarReminderResult.permissionDenied =>
          'Tarea guardada, pero no se permitió el aviso.',
        CalendarReminderResult.unsupportedPlatform =>
          'Tarea guardada; los avisos no están disponibles en esta plataforma.',
        CalendarReminderResult.none
            when _status != ProjectTaskStatus.done &&
                _reminderMinutesBefore != null =>
          'Tarea guardada; la hora del aviso ya pasó.',
        CalendarReminderResult.none || null => null,
      };
      if (message != null) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(message)));
      }
      context.pop();
    } on ProjectReminderSchedulingException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'La tarea se guardó, pero falló el aviso del calendario: $error',
            ),
          ),
        );
        context.pop();
      }
    } on Object catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('No se pudo guardar la tarea: $error')),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  String _formatDate(DateTime value) =>
      '${value.day.toString().padLeft(2, '0')}/${value.month.toString().padLeft(2, '0')}/${value.year}';
}
