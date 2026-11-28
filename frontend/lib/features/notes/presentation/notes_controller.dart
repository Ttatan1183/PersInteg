import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../data/note_content_codec.dart';
import '../data/note_repository.dart';
import '../domain/note_model.dart';
import '../../auth/presentation/session_controller.dart';

final noteRepositoryProvider = Provider<NoteRepository>(
  (ref) => NoteRepository(ref.watch(sessionControllerProvider).requireUserId),
);

final notesControllerProvider =
    StateNotifierProvider<NotesController, List<Note>>((ref) {
      final repository = ref.watch(noteRepositoryProvider);
      return NotesController(repository);
    });

class NotesController extends StateNotifier<List<Note>> {
  final NoteRepository _repository;
  late final Future<void> _ready;

  NotesController(this._repository) : super([]) {
    _ready = _loadNotes();
  }

  /// Carga las notas almacenadas en disco al iniciar
  Future<void> _loadNotes() async {
    final notes = await _repository.getAllNotes();
    for (final note in notes) {
      _indexNote(note);
    }
    state = notes;
  }

  /// Crea una nueva nota o actualiza una existente
  Future<void> createOrUpdateNote({
    String? uuid,
    required String title,
    required String content,
    String? category,
    bool clearCategory = false,
    String? folder,
    bool clearFolder = false,
    List<String>? tags,
    DateTime? journalDate,
    bool clearJournalDate = false,
    String? attachmentsJson,
  }) async {
    await _ready;
    Note noteToSave;

    if (uuid != null) {
      final existingIndex = state.indexWhere((n) => n.uuid == uuid);
      if (existingIndex != -1) {
        noteToSave = state[existingIndex]
          ..title = title
          ..content = content
          ..updatedAt = DateTime.now();
      } else {
        noteToSave = Note.create(
          uuid: uuid,
          title: title,
          content: content,
          category: category,
          folder: folder,
          tags: tags ?? const [],
          journalDate: journalDate,
          attachmentsJson: attachmentsJson ?? '[]',
        );
      }
    } else {
      noteToSave = Note.create(
        uuid: DateTime.now().microsecondsSinceEpoch.toString(),
        title: title,
        content: content,
        category: category,
        folder: folder,
        tags: tags ?? const [],
        journalDate: journalDate,
        attachmentsJson: attachmentsJson ?? '[]',
      );
    }

    if (category != null || clearCategory) {
      final value = category?.trim();
      noteToSave.category = value == null || value.isEmpty ? null : value;
    }
    if (folder != null || clearFolder) {
      final value = folder?.trim();
      noteToSave.folder = value == null || value.isEmpty ? null : value;
    }
    if (tags != null) {
      noteToSave.tags = tags
          .map((tag) => tag.trim())
          .where((tag) => tag.isNotEmpty)
          .toSet()
          .toList();
    }
    if (journalDate != null || clearJournalDate) {
      noteToSave.journalDate = journalDate;
    }
    if (attachmentsJson != null) {
      noteToSave.attachmentsJson = attachmentsJson;
    }
    _indexNote(noteToSave);

    await _repository.saveNote(noteToSave);
    state = [
      ...state.where((note) => note.uuid != noteToSave.uuid),
      noteToSave,
    ];
  }

  /// Elimina una nota de la base de datos física
  Future<void> deleteNote(String uuid) async {
    await _ready;
    await _repository.deleteNoteByUuid(uuid);
    state = state.where((note) => note.uuid != uuid).toList();
  }

  /// Cambia el estado de archivado
  Future<void> toggleArchive(String uuid) async {
    await _ready;
    final index = state.indexWhere((n) => n.uuid == uuid);
    if (index != -1) {
      final note = state[index]..isArchived = !state[index].isArchived;
      await _repository.saveNote(note);
      state = [...state];
    }
  }

  /// Restaura una nota eliminada
  Future<void> restoreNote(Note note) async {
    await _ready;
    _indexNote(note);
    await _repository.saveNote(note);
    state = [...state.where((savedNote) => savedNote.uuid != note.uuid), note];
  }

  void _indexNote(Note note) {
    note.previewText = NoteContentCodec.plainText(note.content);
    note.searchText = [
      note.title,
      note.previewText,
      note.category ?? '',
      note.folder ?? '',
      ...note.tags,
    ].join(' ').toLowerCase();
  }
}
