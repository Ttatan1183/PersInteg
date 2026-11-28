import 'dart:convert';

import 'package:flutter_quill/flutter_quill.dart';
import 'package:markdown/markdown.dart' as markdown;
import 'package:markdown_quill/markdown_quill.dart';

class NoteContentCodec {
  static const _formatVersion = 1;
  static const _formatKey = 'persinteg.note';

  static Document decode(String content) {
    final envelopePrefix = '{"$_formatKey":$_formatVersion,"ops":';
    if (content.startsWith(envelopePrefix)) {
      final decoded = jsonDecode(content);
      if (decoded is! Map<String, dynamic> ||
          decoded[_formatKey] != _formatVersion ||
          decoded['ops'] is! List) {
        throw const FormatException('El formato enriquecido de la nota no es válido.');
      }

      final operations = decoded['ops'] as List;
      if (!operations.every((operation) => operation is Map<String, dynamic>)) {
        throw const FormatException('Las operaciones de la nota no son válidas.');
      }

      return Document.fromJson(operations);
    }

    if (content.trim().isEmpty) {
      return Document();
    }

    final delta = MarkdownToDelta(
      markdownDocument: markdown.Document(encodeHtml: false),
    ).convert(content);
    return Document.fromJson(delta.toJson());
  }

  static String encode(Document document) {
    return jsonEncode({
      _formatKey: _formatVersion,
      'ops': document.toDelta().toJson(),
    });
  }

  static String plainText(String content) {
    return decode(content).toPlainText().trim().replaceAll(RegExp(r'\s+'), ' ');
  }
}
