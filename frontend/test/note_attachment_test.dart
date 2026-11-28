import 'package:flutter_test/flutter_test.dart';
import 'package:persinteg/features/notes/domain/note_attachment.dart';

void main() {
  test('round-trips file, image, and link attachments', () {
    const attachments = [
      NoteAttachment(
        name: 'reporte.pdf',
        location: '/local/reporte.pdf',
        type: NoteAttachmentType.file,
      ),
      NoteAttachment(
        name: 'foto.jpg',
        location: '/local/foto.jpg',
        type: NoteAttachmentType.image,
      ),
      NoteAttachment(
        name: 'Sitio',
        location: 'https://example.com',
        type: NoteAttachmentType.link,
      ),
    ];

    final decoded = NoteAttachment.decodeList(
      NoteAttachment.encodeList(attachments),
    );

    expect(decoded, hasLength(3));
    expect(decoded.map((item) => item.type), [
      NoteAttachmentType.file,
      NoteAttachmentType.image,
      NoteAttachmentType.link,
    ]);
    expect(decoded.last.location, 'https://example.com');
  });

  test('rejects malformed attachment data', () {
    expect(
      () => NoteAttachment.decodeList('{"not":"a list"}'),
      throwsFormatException,
    );
    expect(
      () => NoteAttachment.decodeList(
        '[{"name":"bad","location":"x","type":"unknown"}]',
      ),
      throwsFormatException,
    );
  });
}
