import 'package:isar/isar.dart';

// Esta línea es crucial. Le dice a Dart que incluya el archivo generado por Isar.
// Dará error hasta que ejecutemos el generador de código en el siguiente paso.
part 'note_model.g.dart';

@collection
class Note {
  // Isar requiere un ID numérico autoincremental local
  Id id = Isar.autoIncrement;

  // Mantenemos tu UUID como un índice único para cuando sincronicemos con tu backend NestJS
  @Index(unique: true)
  late String uuid;

  late String title;
  late String content;
  late DateTime createdAt;
  late DateTime updatedAt;
  late bool isArchived;
  String? category;
  String? folder;
  List<String> tags = [];
  DateTime? journalDate;
  String attachmentsJson = '[]';
  @ignore
  String searchText = '';
  @ignore
  String previewText = '';

  // Constructor por defecto necesario para Isar
  Note();

  // Constructor factory para facilitar la creación de nuevas notas en el controlador
  factory Note.create({
    required String uuid,
    required String title,
    required String content,
    bool isArchived = false,
    String? category,
    String? folder,
    List<String> tags = const [],
    DateTime? journalDate,
    String attachmentsJson = '[]',
  }) {
    return Note()
      ..uuid = uuid
      ..title = title
      ..content = content
      ..createdAt = DateTime.now()
      ..updatedAt = DateTime.now()
      ..isArchived = isArchived
      ..category = category
      ..folder = folder
      ..tags = List<String>.of(tags)
      ..journalDate = journalDate
      ..attachmentsJson = attachmentsJson;
  }
}
