import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:persinteg/features/notes/data/note_content_codec.dart';

void main() {
  group('NoteContentCodec', () {
    test('opens Markdown notes with their inline formatting', () {
      final document = NoteContentCodec.decode(
        '# Mi nota\n\nTexto **importante** y _cursiva_.',
      );
      final operations = document.toDelta().toJson();

      expect(document.toPlainText(), contains('Mi nota'));
      expect(document.toPlainText(), contains('Texto importante y cursiva.'));
      expect(
        operations.any(
          (operation) =>
              operation['attributes'] is Map<String, dynamic> &&
              (operation['attributes'] as Map<String, dynamic>)['bold'] == true,
        ),
        isTrue,
      );
    });

    test('round-trips rich formatting without changing existing text', () {
      final document = NoteContentCodec.decode('**Texto importante**');
      final storedContent = NoteContentCodec.encode(document);
      final decodedEnvelope = jsonDecode(storedContent) as Map<String, dynamic>;
      final reopened = NoteContentCodec.decode(storedContent);

      expect(decodedEnvelope['persinteg.note'], 1);
      expect(reopened.toPlainText(), document.toPlainText());
      expect(reopened.toDelta().toJson(), document.toDelta().toJson());
    });

    test('opens empty notes as an editable document', () {
      expect(NoteContentCodec.decode('').toPlainText(), '\n');
    });

    test('rejects malformed saved rich-text data', () {
      expect(
        () => NoteContentCodec.decode('{"persinteg.note":1,"ops":"invalid"}'),
        throwsFormatException,
      );
    });
  });
}
