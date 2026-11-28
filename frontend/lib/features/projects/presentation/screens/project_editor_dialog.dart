import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../domain/project.dart';
import '../project_controller.dart';

Future<Project?> showProjectEditorDialog(
  BuildContext context, {
  Project? existingProject,
}) {
  return showDialog<Project>(
    context: context,
    builder: (_) => _ProjectEditorDialog(existingProject: existingProject),
  );
}

class _ProjectEditorDialog extends StatefulWidget {
  const _ProjectEditorDialog({this.existingProject});

  final Project? existingProject;

  @override
  State<_ProjectEditorDialog> createState() => _ProjectEditorDialogState();
}

class _ProjectEditorDialogState extends State<_ProjectEditorDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _descriptionController;
  late final TextEditingController _customCategoryController;
  late String _category;
  late int _colorValue;

  static const _colors = [
    AppColors.projects,
    Color(0xFF00BFFF),
    Color(0xFFFF5500),
    Color(0xFFCC29FF),
    Color(0xFFFFC857),
    Color(0xFF5AD2A0),
  ];

  @override
  void initState() {
    super.initState();
    final project = widget.existingProject;
    _nameController = TextEditingController(text: project?.name ?? '');
    _descriptionController = TextEditingController(
      text: project?.description ?? '',
    );
    _customCategoryController = TextEditingController(
      text: project?.customCategory ?? '',
    );
    _category = project?.category ?? ProjectCategory.personal;
    _colorValue = project?.colorValue ?? AppColors.projects.toARGB32();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _descriptionController.dispose();
    _customCategoryController.dispose();
    super.dispose();
  }

  void _save() {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    final existing = widget.existingProject;
    final project =
        Project.create(
            uuid: existing?.uuid ?? generateProjectLocalUuid(),
            name: _nameController.text,
            category: _category,
            description: _descriptionController.text,
            customCategory: _category == ProjectCategory.custom
                ? _customCategoryController.text
                : null,
            colorValue: _colorValue,
            createdAt: existing?.createdAt,
          )
          ..id = existing?.id ?? Project().id
          ..isArchived = existing?.isArchived ?? false
          ..relatedNoteUuids = List.of(existing?.relatedNoteUuids ?? const []);
    Navigator.pop(context, project);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: AppColors.card,
      title: Text(
        widget.existingProject == null ? 'Nuevo proyecto' : 'Editar proyecto',
      ),
      content: SizedBox(
        width: 460,
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: _nameController,
                  autofocus: true,
                  maxLength: 80,
                  decoration: const InputDecoration(labelText: 'Nombre'),
                  validator: (value) => value?.trim().isEmpty == true
                      ? 'Escribe un nombre para el proyecto.'
                      : null,
                ),
                TextFormField(
                  controller: _descriptionController,
                  maxLines: 3,
                  maxLength: 400,
                  decoration: const InputDecoration(
                    labelText: 'Descripción',
                    alignLabelWithHint: true,
                  ),
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  initialValue: _category,
                  decoration: const InputDecoration(labelText: 'Categoría'),
                  items: const [
                    DropdownMenuItem(
                      value: ProjectCategory.software,
                      child: Text('Software'),
                    ),
                    DropdownMenuItem(
                      value: ProjectCategory.university,
                      child: Text('Universidad'),
                    ),
                    DropdownMenuItem(
                      value: ProjectCategory.personal,
                      child: Text('Personal'),
                    ),
                    DropdownMenuItem(
                      value: ProjectCategory.longTerm,
                      child: Text('Meta a largo plazo'),
                    ),
                    DropdownMenuItem(
                      value: ProjectCategory.custom,
                      child: Text('Otra categoría'),
                    ),
                  ],
                  onChanged: (value) {
                    if (value != null) {
                      setState(() => _category = value);
                    }
                  },
                ),
                if (_category == ProjectCategory.custom)
                  TextFormField(
                    controller: _customCategoryController,
                    maxLength: 40,
                    decoration: const InputDecoration(
                      labelText: 'Nombre de la categoría',
                    ),
                    validator: (value) =>
                        _category == ProjectCategory.custom &&
                            (value?.trim().isEmpty ?? true)
                        ? 'Escribe la categoría.'
                        : null,
                  ),
                const SizedBox(height: 16),
                Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    'Color del proyecto',
                    style: Theme.of(context).textTheme.labelLarge,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 10,
                  children: [
                    for (final color in _colors)
                      ChoiceChip(
                        label: const SizedBox.shrink(),
                        avatar: CircleAvatar(
                          backgroundColor: color,
                          radius: 11,
                        ),
                        selected: _colorValue == color.toARGB32(),
                        onSelected: (_) =>
                            setState(() => _colorValue = color.toARGB32()),
                        showCheckmark: false,
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        FilledButton(onPressed: _save, child: const Text('Guardar')),
      ],
    );
  }
}
