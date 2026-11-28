import 'dart:convert';

enum NoteAttachmentType { file, image, link }

class NoteAttachment {
  const NoteAttachment({
    required this.name,
    required this.location,
    required this.type,
  });

  final String name;
  final String location;
  final NoteAttachmentType type;

  Map<String, Object> toJson() => {
    'name': name,
    'location': location,
    'type': type.name,
  };

  factory NoteAttachment.fromJson(Map<String, dynamic> json) {
    final name = json['name'];
    final location = json['location'];
    final typeName = json['type'];
    if (name is! String || location is! String || typeName is! String) {
      throw const FormatException('Los datos del adjunto no son válidos.');
    }

    final type = NoteAttachmentType.values.where(
      (value) => value.name == typeName,
    );
    if (type.isEmpty) {
      throw const FormatException('El tipo de adjunto no es compatible.');
    }

    return NoteAttachment(name: name, location: location, type: type.first);
  }

  static List<NoteAttachment> decodeList(String source) {
    final decoded = jsonDecode(source);
    if (decoded is! List) {
      throw const FormatException('La lista de adjuntos no es válida.');
    }
    return decoded.map((item) {
      if (item is! Map<String, dynamic>) {
        throw const FormatException('Los datos del adjunto no son válidos.');
      }
      return NoteAttachment.fromJson(item);
    }).toList();
  }

  static String encodeList(List<NoteAttachment> attachments) =>
      jsonEncode(attachments.map((attachment) => attachment.toJson()).toList());
}
