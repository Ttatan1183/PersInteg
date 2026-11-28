import 'package:isar/isar.dart';

import '../../../core/storage/app_database.dart';
import '../domain/note_model.dart';

class NoteRepository {
  NoteRepository(this.userId);

  final String userId;

  /// Inicializa la base de datos Isar en el directorio del dispositivo
  Future<Isar> get db => AppDatabase.open(userId);

  /// Obtiene todas las notas guardadas
  Future<List<Note>> getAllNotes() async {
    final isar = await db;
    return await isar.notes.where().findAll();
  }

  /// Inserta o actualiza una nota en la base de datos
  Future<void> saveNote(Note note) async {
    final isar = await db;
    await isar.writeTxn(() async {
      await isar.notes.put(note);
    });
  }

  /// Elimina una nota por su UUID
  Future<void> deleteNoteByUuid(String uuid) async {
    final isar = await db;
    await isar.writeTxn(() async {
      await isar.notes.filter().uuidEqualTo(uuid).deleteAll();
    });
  }
}
