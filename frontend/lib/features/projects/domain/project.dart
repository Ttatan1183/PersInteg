import 'package:isar/isar.dart';

part 'project.g.dart';

class ProjectCategory {
  static const software = 'software';
  static const university = 'university';
  static const personal = 'personal';
  static const longTerm = 'long_term';
  static const custom = 'custom';

  static const values = [software, university, personal, longTerm, custom];

  static String label(String value, {String? customLabel}) {
    return switch (value) {
      software => 'Software',
      university => 'Universidad',
      personal => 'Personal',
      longTerm => 'Meta a largo plazo',
      custom =>
        customLabel?.trim().isNotEmpty == true ? customLabel!.trim() : 'Otro',
      _ => value,
    };
  }
}

@collection
class Project {
  Id id = Isar.autoIncrement;

  @Index(unique: true)
  late String uuid;

  late String name;
  String? description;

  @Index()
  late String category;

  String? customCategory;
  int colorValue = 0xFF00E676;
  bool isArchived = false;
  List<String> relatedNoteUuids = [];
  late DateTime createdAt;
  late DateTime updatedAt;

  Project();

  factory Project.create({
    required String uuid,
    required String name,
    required String category,
    String? description,
    String? customCategory,
    int colorValue = 0xFF00E676,
    DateTime? createdAt,
  }) {
    final now = createdAt ?? DateTime.now().toUtc();
    return Project()
      ..uuid = uuid
      ..name = name.trim()
      ..description = _cleanOptionalText(description)
      ..category = category
      ..customCategory = _cleanOptionalText(customCategory)
      ..colorValue = colorValue
      ..createdAt = now
      ..updatedAt = now;
  }

  static String? _cleanOptionalText(String? value) {
    final cleaned = value?.trim();
    return cleaned == null || cleaned.isEmpty ? null : cleaned;
  }
}
