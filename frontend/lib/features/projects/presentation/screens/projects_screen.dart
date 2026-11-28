import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/app_colors.dart';
import '../../domain/project.dart';
import '../project_controller.dart';
import 'project_editor_dialog.dart';

class ProjectsScreen extends ConsumerStatefulWidget {
  const ProjectsScreen({super.key});

  @override
  ConsumerState<ProjectsScreen> createState() => _ProjectsScreenState();
}

class _ProjectsScreenState extends ConsumerState<ProjectsScreen> {
  String? _selectedCategory;

  @override
  Widget build(BuildContext context) {
    final projects = ref.watch(projectsControllerProvider);
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        title: const Text('Proyectos'),
      ),
      body: SafeArea(
        child: projects.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (error, stackTrace) => _buildError(error),
          data: (items) {
            final visibleProjects = items
                .where((project) => !project.isArchived)
                .where(
                  (project) =>
                      _selectedCategory == null ||
                      project.category == _selectedCategory,
                )
                .toList(growable: false);
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildIntroduction(items.length),
                _buildCategoryFilters(),
                Expanded(
                  child: visibleProjects.isEmpty
                      ? _buildEmptyState(items.isEmpty)
                      : ListView.separated(
                          padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
                          itemCount: visibleProjects.length,
                          separatorBuilder: (_, _) =>
                              const SizedBox(height: 10),
                          itemBuilder: (context, index) =>
                              _buildProjectCard(visibleProjects[index]),
                        ),
                ),
              ],
            );
          },
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'projects-add-project',
        backgroundColor: AppColors.projects,
        foregroundColor: AppColors.background,
        onPressed: _createProject,
        icon: const Icon(Icons.add),
        label: const Text('Nuevo proyecto'),
      ),
    );
  }

  Widget _buildIntroduction(int count) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '$count ${count == 1 ? 'proyecto' : 'proyectos'}',
            style: const TextStyle(
              color: AppColors.textSecondary,
              fontSize: 13,
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            'Convierte tus planes en pasos concretos.',
            style: TextStyle(color: AppColors.textPrimary, fontSize: 15),
          ),
        ],
      ),
    );
  }

  Widget _buildCategoryFilters() {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        children: [
          _categoryChip('Todos', null),
          for (final category in [
            ProjectCategory.software,
            ProjectCategory.university,
            ProjectCategory.personal,
            ProjectCategory.longTerm,
          ])
            _categoryChip(ProjectCategory.label(category), category),
        ],
      ),
    );
  }

  Widget _categoryChip(String label, String? category) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ChoiceChip(
        label: Text(label),
        selected: _selectedCategory == category,
        onSelected: (_) => setState(() => _selectedCategory = category),
        selectedColor: AppColors.projects.withValues(alpha: 0.18),
        backgroundColor: AppColors.card,
        side: BorderSide(
          color: _selectedCategory == category
              ? AppColors.projects.withValues(alpha: 0.55)
              : Colors.white.withValues(alpha: 0.08),
        ),
      ),
    );
  }

  Widget _buildProjectCard(Project project) {
    final color = Color(project.colorValue);
    return Card(
      color: AppColors.card,
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => context.push('/proyectos/${project.uuid}'),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(_categoryIcon(project.category), color: color),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      project.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppColors.textPrimary,
                        fontWeight: FontWeight.w600,
                        fontSize: 16,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      ProjectCategory.label(
                        project.category,
                        customLabel: project.customCategory,
                      ),
                      style: TextStyle(color: color, fontSize: 12),
                    ),
                    if (project.description != null) ...[
                      const SizedBox(height: 4),
                      Text(
                        project.description!,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const Icon(Icons.chevron_right, color: AppColors.textSecondary),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyState(bool noProjects) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              noProjects ? Icons.rocket_launch_outlined : Icons.filter_alt_off,
              color: AppColors.projects,
              size: 42,
            ),
            const SizedBox(height: 12),
            Text(
              noProjects
                  ? 'Empieza con un proyecto'
                  : 'No hay proyectos en esta categoría',
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: AppColors.textPrimary,
                fontSize: 17,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              noProjects
                  ? 'Universidad, software, vida personal o una meta que quieras alcanzar.'
                  : 'Elige otra categoría o crea un proyecto nuevo.',
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppColors.textSecondary),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildError(Object error) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.error_outline, color: Colors.redAccent, size: 36),
            const SizedBox(height: 12),
            const Text('No se pudieron cargar los proyectos.'),
            const SizedBox(height: 8),
            Text(
              error.toString(),
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppColors.textSecondary),
            ),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: () => ref.invalidate(projectsControllerProvider),
              child: const Text('Reintentar'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _createProject() async {
    final project = await showProjectEditorDialog(context);
    if (project == null || !mounted) {
      return;
    }

    try {
      await ref.read(projectsControllerProvider.notifier).saveProject(project);
    } on Exception catch (error) {
      if (mounted) {
        _showMessage('No se pudo guardar el proyecto: $error');
      }
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  IconData _categoryIcon(String category) => switch (category) {
    ProjectCategory.software => Icons.code,
    ProjectCategory.university => Icons.school_outlined,
    ProjectCategory.longTerm => Icons.flag_outlined,
    ProjectCategory.personal => Icons.spa_outlined,
    _ => Icons.lightbulb_outline,
  };
}
