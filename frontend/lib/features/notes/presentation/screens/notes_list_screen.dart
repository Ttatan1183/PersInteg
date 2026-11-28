import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../../core/theme/app_colors.dart';
import '../../domain/note_model.dart';
import '../notes_controller.dart';

class NotesListScreen extends ConsumerStatefulWidget {
  const NotesListScreen({super.key});

  @override
  ConsumerState<NotesListScreen> createState() => _NotesListScreenState();
}

class _NotesListScreenState extends ConsumerState<NotesListScreen> {
  final TextEditingController _searchController = TextEditingController();
  bool _showArchived = false;
  String _searchQuery = '';
  String? _selectedCategory;
  String? _selectedTag;
  DateTimeRange? _dateRange;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final notes = ref.watch(notesControllerProvider);
    final query = _searchQuery.trim().toLowerCase();
    final displayedNotes = notes.where((note) {
      if (note.isArchived != _showArchived) {
        return false;
      }
      if (query.isNotEmpty && !note.searchText.contains(query)) {
        return false;
      }
      if (_selectedCategory != null && note.category != _selectedCategory) {
        return false;
      }
      if (_selectedTag != null &&
          !note.tags.any(
            (tag) => tag.toLowerCase() == _selectedTag!.toLowerCase(),
          )) {
        return false;
      }
      final noteDate = note.journalDate ?? note.updatedAt;
      if (_dateRange != null) {
        final noteDay = DateTime(noteDate.year, noteDate.month, noteDate.day);
        final startDay = DateTime(
          _dateRange!.start.year,
          _dateRange!.start.month,
          _dateRange!.start.day,
        );
        final endDay = DateTime(
          _dateRange!.end.year,
          _dateRange!.end.month,
          _dateRange!.end.day,
        );
        if (noteDay.isBefore(startDay) || noteDay.isAfter(endDay)) {
          return false;
        }
      }
      return true;
    }).toList()..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        elevation: 0,
        title: Text(
          'Notas',
          style: GoogleFonts.dmSerifDisplay(
            color: AppColors.textPrimary,
            fontSize: 24,
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'Nueva entrada de diario',
            onPressed: () {
              final now = DateTime.now();
              context.push(
                '/notas/editor',
                extra: DateTime(now.year, now.month, now.day),
              );
            },
            icon: const Icon(Icons.calendar_today_outlined),
          ),
          IconButton(
            tooltip: 'Crear nota',
            onPressed: () => context.push('/notas/editor'),
            icon: const Icon(Icons.add, color: AppColors.notes),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildHeader(notes.length),
            _buildFilters(notes),
            Expanded(
              child: displayedNotes.isEmpty
                  ? _buildEmptyState(query.isNotEmpty)
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                      itemCount: displayedNotes.length,
                      separatorBuilder: (context, index) =>
                          const SizedBox(height: 10),
                      itemBuilder: (context, index) =>
                          _buildNoteCard(displayedNotes[index]),
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader(int totalNotes) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '$totalNotes ${totalNotes == 1 ? 'nota' : 'notas'}',
            style: GoogleFonts.outfit(
              color: AppColors.textSecondary,
              fontSize: 13,
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _searchController,
            onChanged: (value) => setState(() => _searchQuery = value),
            style: const TextStyle(color: AppColors.textPrimary, fontSize: 14),
            decoration: InputDecoration(
              hintText: 'Buscar en tus notas',
              hintStyle: const TextStyle(color: AppColors.textSecondary),
              filled: true,
              fillColor: AppColors.inputFill,
              prefixIcon: const Icon(
                Icons.search,
                color: AppColors.textSecondary,
              ),
              suffixIcon: _searchQuery.isNotEmpty
                  ? IconButton(
                      tooltip: 'Limpiar búsqueda',
                      onPressed: () {
                        _searchController.clear();
                        setState(() => _searchQuery = '');
                      },
                      icon: const Icon(
                        Icons.close,
                        color: AppColors.textSecondary,
                        size: 18,
                      ),
                    )
                  : null,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide(
                  color: AppColors.textSecondary.withValues(alpha: 0.16),
                ),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide(
                  color: AppColors.textSecondary.withValues(alpha: 0.16),
                ),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: const BorderSide(color: AppColors.notes),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFilters(List<Note> notes) {
    final categories =
        notes
            .map((note) => note.category)
            .whereType<String>()
            .where((category) => category.isNotEmpty)
            .toSet()
            .toList()
          ..sort();
    final tags = notes.expand((note) => note.tags).toSet().toList()..sort();

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
      child: Column(
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              _buildFilterChip(
                'Mis notas',
                selected: !_showArchived,
                archived: false,
              ),
              _buildFilterChip(
                'Archivadas',
                selected: _showArchived,
                archived: true,
              ),
              ActionChip(
                avatar: const Icon(Icons.tune, size: 17),
                label: Text(_hasActiveFilters ? 'Filtros activos' : 'Filtrar'),
                onPressed: () => _openFilters(categories, tags),
              ),
            ],
          ),
        ],
      ),
    );
  }

  bool get _hasActiveFilters =>
      _selectedCategory != null || _selectedTag != null || _dateRange != null;

  Future<void> _openFilters(List<String> categories, List<String> tags) async {
    var category = _selectedCategory;
    var tag = _selectedTag;
    var dateRange = _dateRange;

    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.card,
      isScrollControlled: true,
      builder: (sheetContext) => StatefulBuilder(
        builder: (context, setSheetState) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Filtrar notas',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String?>(
                  initialValue: category,
                  decoration: const InputDecoration(labelText: 'Categoría'),
                  items: [
                    const DropdownMenuItem<String?>(
                      value: null,
                      child: Text('Todas'),
                    ),
                    for (final item in categories)
                      DropdownMenuItem<String?>(value: item, child: Text(item)),
                  ],
                  onChanged: (value) => setSheetState(() => category = value),
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<String?>(
                  initialValue: tag,
                  decoration: const InputDecoration(labelText: 'Etiqueta'),
                  items: [
                    const DropdownMenuItem<String?>(
                      value: null,
                      child: Text('Todas'),
                    ),
                    for (final item in tags)
                      DropdownMenuItem<String?>(value: item, child: Text(item)),
                  ],
                  onChanged: (value) => setSheetState(() => tag = value),
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.date_range),
                  title: Text(
                    dateRange == null
                        ? 'Cualquier fecha'
                        : '${_formatDate(dateRange!.start)} – ${_formatDate(dateRange!.end)}',
                  ),
                  onTap: () async {
                    final selected = await showDateRangePicker(
                      context: sheetContext,
                      firstDate: DateTime(2000),
                      lastDate: DateTime(2100),
                      initialDateRange: dateRange,
                    );
                    if (selected != null) {
                      setSheetState(() => dateRange = selected);
                    }
                  },
                ),
                Row(
                  children: [
                    TextButton(
                      onPressed: () {
                        setState(() {
                          _selectedCategory = null;
                          _selectedTag = null;
                          _dateRange = null;
                        });
                        Navigator.pop(sheetContext);
                      },
                      child: const Text('Limpiar'),
                    ),
                    const Spacer(),
                    FilledButton(
                      onPressed: () {
                        setState(() {
                          _selectedCategory = category;
                          _selectedTag = tag;
                          _dateRange = dateRange;
                        });
                        Navigator.pop(sheetContext);
                      },
                      child: const Text('Aplicar'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildFilterChip(
    String label, {
    required bool selected,
    required bool archived,
  }) {
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) => setState(() => _showArchived = archived),
      showCheckmark: false,
      labelStyle: TextStyle(
        color: selected ? AppColors.textPrimary : AppColors.textSecondary,
        fontSize: 13,
        fontWeight: selected ? FontWeight.w600 : FontWeight.normal,
      ),
      selectedColor: AppColors.notes.withValues(alpha: 0.2),
      backgroundColor: AppColors.card,
      side: BorderSide(
        color: selected
            ? AppColors.notes.withValues(alpha: 0.55)
            : AppColors.textSecondary.withValues(alpha: 0.14),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 8),
    );
  }

  Widget _buildEmptyState(bool isSearching) {
    final title = isSearching
        ? 'No encontramos esa nota'
        : _showArchived
        ? 'Tu archivo está vacío'
        : 'Empieza con una idea';
    final subtitle = isSearching
        ? 'Prueba con otro título o palabra.'
        : _showArchived
        ? 'Las notas que archives aparecerán aquí.'
        : 'Guarda aquí lo que quieras recordar.';

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(
                color: AppColors.notes.withValues(alpha: 0.12),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.description_outlined,
                color: AppColors.notes,
                size: 30,
              ),
            ),
            const SizedBox(height: 18),
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: AppColors.textPrimary,
                fontSize: 18,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: AppColors.textSecondary,
                fontSize: 14,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildNoteCard(Note note) {
    final preview = note.previewText;
    final labels = <String>[
      ...[note.category, note.folder].whereType<String>(),
      ...note.tags,
      if (note.journalDate case final date?)
        'Diario ${date.day}/${date.month}/${date.year}',
    ];

    return Dismissible(
      key: ValueKey(note.uuid),
      direction: DismissDirection.endToStart,
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 20),
        decoration: BoxDecoration(
          color: Colors.redAccent.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(18),
        ),
        child: const Icon(Icons.delete_outline, color: Colors.redAccent),
      ),
      onDismissed: (direction) {
        ref.read(notesControllerProvider.notifier).deleteNote(note.uuid);
        ScaffoldMessenger.of(context)
          ..clearSnackBars()
          ..showSnackBar(
            SnackBar(
              content: const Text('Nota eliminada'),
              backgroundColor: AppColors.card,
              behavior: SnackBarBehavior.floating,
              action: SnackBarAction(
                label: 'Deshacer',
                textColor: AppColors.notes,
                onPressed: () {
                  ref.read(notesControllerProvider.notifier).restoreNote(note);
                },
              ),
            ),
          );
      },
      child: Material(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          onTap: () => context.push('/notas/editor', extra: note),
          borderRadius: BorderRadius.circular(18),
          child: Container(
            padding: const EdgeInsets.fromLTRB(16, 15, 16, 14),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: AppColors.textSecondary.withValues(alpha: 0.1),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        note.title.isNotEmpty ? note.title : 'Sin título',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppColors.textPrimary,
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    const Icon(Icons.circle, color: AppColors.notes, size: 7),
                    const SizedBox(width: 6),
                    Text(
                      _formatDate(note.updatedAt),
                      style: const TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
                if (labels.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: [
                      for (final label in labels)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.notes.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            label,
                            style: const TextStyle(
                              color: AppColors.textSecondary,
                              fontSize: 10,
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
                if (preview.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(
                    preview,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 13,
                      height: 1.4,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  String _formatDate(DateTime dateTime) {
    final date = dateTime.toLocal();
    final now = DateTime.now();
    if (date.year == now.year &&
        date.month == now.month &&
        date.day == now.day) {
      return 'HOY';
    }

    const months = [
      'ENE',
      'FEB',
      'MAR',
      'ABR',
      'MAY',
      'JUN',
      'JUL',
      'AGO',
      'SEP',
      'OCT',
      'NOV',
      'DIC',
    ];
    return '${date.day} ${months[date.month - 1]}';
  }
}
