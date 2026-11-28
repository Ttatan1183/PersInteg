import 'dart:async';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_quill/flutter_quill.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:open_filex/open_filex.dart';
import 'package:path_provider/path_provider.dart';
import 'package:speech_to_text/speech_to_text.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../auth/presentation/session_controller.dart';
import '../../data/note_content_codec.dart';
import '../../domain/note_attachment.dart';
import '../../domain/note_model.dart';
import '../notes_controller.dart';

class NoteEditorScreen extends ConsumerStatefulWidget {
  final Note? existingNote;
  final DateTime? journalDate;

  const NoteEditorScreen({super.key, this.existingNote, this.journalDate});

  @override
  ConsumerState<NoteEditorScreen> createState() => _NoteEditorScreenState();
}

class _NoteEditorScreenState extends ConsumerState<NoteEditorScreen> {
  static const _textColors = [
    Colors.white,
    Color(0xFFA09DB0),
    Color(0xFFFF5500),
    Color(0xFFCC29FF),
    Color(0xFF00BFFF),
    Color(0xFF00E676),
  ];

  static const _highlightColors = [
    Color(0xFF1E1A2D),
    Color(0xFF46210F),
    Color(0xFF37144A),
    Color(0xFF0D3040),
    Color(0xFF15351F),
  ];

  late final TextEditingController _titleController;
  late final QuillController _contentController;
  late final StreamSubscription<DocChange> _documentSubscription;
  final FocusNode _editorFocusNode = FocusNode();
  final ScrollController _editorScrollController = ScrollController();
  final SpeechToText _speech = SpeechToText();
  Timer? _autosaveTimer;
  String? _noteUuid;
  String _saveStatus = 'Guardado';
  bool _isSaving = false;
  bool _saveRequested = false;
  bool _closeAfterSaveRequested = false;
  bool _showFormattingPanel = false;
  int _editRevision = 0;
  String? _category;
  String? _folder;
  List<String> _tags = [];
  List<NoteAttachment> _attachments = [];
  DateTime? _journalDate;
  bool _isDictating = false;

  @override
  void initState() {
    super.initState();
    _noteUuid = widget.existingNote?.uuid;
    _category = widget.existingNote?.category;
    _folder = widget.existingNote?.folder;
    _tags = List<String>.of(widget.existingNote?.tags ?? const []);
    _attachments = NoteAttachment.decodeList(
      widget.existingNote?.attachmentsJson ?? '[]',
    );
    _journalDate = widget.journalDate ?? widget.existingNote?.journalDate;
    _titleController = TextEditingController(
      text: widget.existingNote?.title ?? '',
    )..addListener(_scheduleAutosave);
    _contentController = QuillController(
      document: NoteContentCodec.decode(widget.existingNote?.content ?? ''),
      selection: const TextSelection.collapsed(offset: 0),
    );
    _documentSubscription = _contentController.changes.listen((change) {
      if (change.source == ChangeSource.local) {
        _scheduleAutosave();
      }
    });
  }

  @override
  void dispose() {
    _autosaveTimer?.cancel();
    unawaited(_speech.stop());
    unawaited(_documentSubscription.cancel());
    _titleController
      ..removeListener(_scheduleAutosave)
      ..dispose();
    _contentController.dispose();
    _editorFocusNode.dispose();
    _editorScrollController.dispose();
    super.dispose();
  }

  bool get _hasNoteData =>
      _titleController.text.trim().isNotEmpty ||
      _contentController.document.toPlainText().trim().isNotEmpty ||
      (_category?.trim().isNotEmpty ?? false) ||
      (_folder?.trim().isNotEmpty ?? false) ||
      _tags.isNotEmpty ||
      _attachments.isNotEmpty ||
      _journalDate != null;

  void _scheduleAutosave() {
    if (!_hasNoteData) {
      return;
    }

    _editRevision++;
    _autosaveTimer?.cancel();
    if (mounted) {
      setState(() => _saveStatus = 'Sin guardar');
    }
    _autosaveTimer = Timer(const Duration(seconds: 2), () {
      unawaited(_saveNote());
    });
  }

  Future<void> _saveNote({bool closeAfterSave = false}) async {
    _autosaveTimer?.cancel();
    if (_isSaving) {
      _saveRequested = true;
      _closeAfterSaveRequested = _closeAfterSaveRequested || closeAfterSave;
      return;
    }

    final title = _titleController.text.trim();
    final content = _contentController.document.toPlainText().trim().isEmpty
        ? ''
        : NoteContentCodec.encode(_contentController.document);

    if (title.isEmpty && content.isEmpty && !_hasNoteData) {
      if (closeAfterSave && mounted) {
        context.pop();
      }
      return;
    }

    _noteUuid ??= DateTime.now().microsecondsSinceEpoch.toString();
    final revisionBeingSaved = _editRevision;
    setState(() {
      _isSaving = true;
      _saveStatus = 'Guardando…';
    });

    try {
      await ref
          .read(notesControllerProvider.notifier)
          .createOrUpdateNote(
            uuid: _noteUuid,
            title: title.isEmpty ? 'Sin título' : title,
            content: content,
            category: _category,
            clearCategory: _category == null,
            folder: _folder,
            clearFolder: _folder == null,
            tags: _tags,
            journalDate: _journalDate,
            clearJournalDate: _journalDate == null,
            attachmentsJson: NoteAttachment.encodeList(_attachments),
          );
    } on Exception catch (error) {
      if (mounted) {
        setState(() {
          _isSaving = false;
          _saveStatus = 'No se pudo guardar';
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error al guardar la nota: $error')),
        );
      }
      return;
    }

    if (!mounted) {
      return;
    }

    setState(() {
      _isSaving = false;
      _saveStatus = revisionBeingSaved == _editRevision
          ? 'Guardado'
          : 'Sin guardar';
    });

    final shouldSaveAgain =
        _saveRequested || revisionBeingSaved != _editRevision;
    final shouldClose = closeAfterSave || _closeAfterSaveRequested;
    _saveRequested = false;
    _closeAfterSaveRequested = false;

    if (shouldSaveAgain) {
      await _saveNote(closeAfterSave: shouldClose);
    } else if (shouldClose) {
      context.pop();
    }
  }

  Future<void> _toggleDictation() async {
    if (_speech.isListening) {
      await _speech.stop();
      if (mounted) {
        setState(() => _isDictating = false);
      }
      return;
    }

    try {
      final available = await _speech.initialize(
        onError: (error) {
          if (!mounted) {
            return;
          }
          setState(() => _isDictating = false);
          _showMessage('Error de dictado: ${error.errorMsg}');
        },
        onStatus: (status) {
          if (mounted) {
            setState(() => _isDictating = status == 'listening');
          }
        },
      );
      if (!available) {
        _showMessage('El dictado no está disponible o falta permiso.');
        return;
      }

      final locale = await _speech.systemLocale();
      await _speech.listen(
        listenOptions: SpeechListenOptions(
          listenMode: ListenMode.dictation,
          partialResults: false,
          listenFor: const Duration(minutes: 1),
          localeId: locale?.localeId,
        ),
        onResult: (result) {
          if (result.finalResult && result.recognizedWords.trim().isNotEmpty) {
            _insertTranscription(result.recognizedWords);
          }
        },
      );
      if (mounted) {
        setState(() => _isDictating = _speech.isListening);
      }
    } on Exception catch (error) {
      if (mounted) {
        setState(() => _isDictating = false);
        _showMessage('No se pudo iniciar el dictado: $error');
      }
    }
  }

  void _insertTranscription(String words) {
    if (!mounted) {
      return;
    }
    final selection = _contentController.selection;
    final start = selection.start.clamp(
      0,
      _contentController.document.length - 1,
    );
    final end = selection.end.clamp(
      start,
      _contentController.document.length - 1,
    );
    final transcription = '${words.trim()} ';
    _contentController.replaceText(
      start,
      end - start,
      transcription,
      TextSelection.collapsed(offset: start + transcription.length),
      ignoreFocus: true,
    );
  }

  Future<void> _showAttachmentOptions() async {
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.card,
      builder: (sheetContext) => SafeArea(
        child: Wrap(
          children: [
            ListTile(
              leading: const Icon(Icons.image_outlined),
              title: const Text('Adjuntar imagen'),
              onTap: () {
                Navigator.pop(sheetContext);
                unawaited(_pickAttachments(FileType.image));
              },
            ),
            ListTile(
              leading: const Icon(Icons.attach_file),
              title: const Text('Adjuntar archivo'),
              onTap: () {
                Navigator.pop(sheetContext);
                unawaited(_pickAttachments(FileType.any));
              },
            ),
            ListTile(
              leading: const Icon(Icons.link),
              title: const Text('Agregar enlace'),
              onTap: () {
                Navigator.pop(sheetContext);
                unawaited(_addLinkAttachment());
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _pickAttachments(FileType type) async {
    final result = await FilePicker.platform.pickFiles(
      type: type,
      allowMultiple: true,
      withData: false,
    );
    if (result == null || !mounted) {
      return;
    }

    try {
      _noteUuid ??= DateTime.now().microsecondsSinceEpoch.toString();
      final userId = ref.read(sessionControllerProvider).requireUserId;
      final documents = await getApplicationDocumentsDirectory();
      final separator = Platform.pathSeparator;
      final attachmentsDirectory = Directory(
        '${documents.path}${separator}notes$separator$userId$separator$_noteUuid$separator'
        'attachments',
      );
      await attachmentsDirectory.create(recursive: true);

      for (var index = 0; index < result.files.length; index++) {
        final pickedFile = result.files[index];
        final sourcePath = pickedFile.path;
        if (sourcePath == null) {
          throw const FormatException(
            'No se pudo acceder al archivo seleccionado.',
          );
        }

        final extension = pickedFile.extension;
        final safeExtension =
            extension != null &&
                RegExp(r'^[A-Za-z0-9]{1,10}$').hasMatch(extension)
            ? '.$extension'
            : '';
        final storedName =
            '${DateTime.now().microsecondsSinceEpoch}_$index$safeExtension';
        final storedPath = '${attachmentsDirectory.path}$separator$storedName';
        await File(sourcePath).copy(storedPath);

        if (!mounted) {
          return;
        }
        setState(() {
          _attachments.add(
            NoteAttachment(
              name: pickedFile.name,
              location: storedPath,
              type: type == FileType.image
                  ? NoteAttachmentType.image
                  : NoteAttachmentType.file,
            ),
          );
        });
        _scheduleAutosave();
      }
    } on Exception catch (error) {
      if (mounted) {
        _showMessage('No se pudieron adjuntar los archivos: $error');
      }
    }
  }

  Future<void> _addLinkAttachment() async {
    final attachment = await showDialog<NoteAttachment>(
      context: context,
      builder: (_) => const _AddNoteLinkDialog(),
    );
    if (attachment == null || !mounted) {
      return;
    }
    setState(() => _attachments.add(attachment));
    _scheduleAutosave();
  }

  Future<void> _openAttachment(NoteAttachment attachment) async {
    if (attachment.type == NoteAttachmentType.link) {
      await _launchExternalLink(attachment.location);
      return;
    }

    try {
      final result = await OpenFilex.open(attachment.location);
      if (result.type != ResultType.done && mounted) {
        _showMessage('No se pudo abrir el archivo: ${result.message}');
      }
    } on Exception catch (error) {
      if (mounted) {
        _showMessage('No se pudo abrir el archivo: $error');
      }
    }
  }

  Future<void> _launchExternalLink(String value) async {
    final uri = Uri.tryParse(value);
    if (uri == null ||
        (uri.scheme != 'https' && uri.scheme != 'http') ||
        uri.host.isEmpty) {
      _showMessage('El enlace no es válido.');
      return;
    }

    final opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!opened && mounted) {
      _showMessage('No se pudo abrir el enlace.');
    }
  }

  void _removeAttachment(NoteAttachment attachment) {
    setState(() => _attachments.remove(attachment));
    _scheduleAutosave();
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  void _chooseColor({required Attribute attribute, required Color color}) {
    _contentController.formatSelection(
      Attribute.clone(attribute, _toHex(color)),
    );
  }

  String _toHex(Color color) {
    final value = color.toARGB32().toRadixString(16).padLeft(8, '0');
    return '#${value.substring(2)}';
  }

  Future<void> _deleteNote() async {
    final note = widget.existingNote;
    if (note == null) {
      return;
    }

    final shouldDelete = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppColors.card,
        title: const Text('Eliminar nota'),
        content: const Text('Esta acción no se puede deshacer.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text(
              'Eliminar',
              style: TextStyle(color: Colors.redAccent),
            ),
          ),
        ],
      ),
    );

    if (shouldDelete != true || !mounted) {
      return;
    }

    await ref.read(notesControllerProvider.notifier).deleteNote(note.uuid);
    if (mounted) {
      context.pop();
    }
  }

  Future<void> _toggleArchive() async {
    final note = widget.existingNote;
    if (note == null) {
      return;
    }

    _autosaveTimer?.cancel();
    await ref.read(notesControllerProvider.notifier).toggleArchive(note.uuid);
    if (mounted) {
      context.pop();
    }
  }

  Future<void> _editOrganization() async {
    final organization = await showDialog<_NoteOrganization>(
      context: context,
      builder: (_) => _NoteOrganizationDialog(
        category: _category ?? '',
        folder: _folder ?? '',
        tags: _tags,
        journalDate: _journalDate,
      ),
    );

    if (organization == null || !mounted) {
      return;
    }

    setState(() {
      _category = organization.category.isEmpty ? null : organization.category;
      _folder = organization.folder.isEmpty ? null : organization.folder;
      _tags = organization.tags;
      _journalDate = organization.journalDate;
    });
    _scheduleAutosave();
  }

  @override
  Widget build(BuildContext context) {
    final existingNote = widget.existingNote;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        leading: IconButton(
          tooltip: 'Volver',
          onPressed: () => _saveNote(closeAfterSave: true),
          icon: const Icon(Icons.arrow_back),
        ),
        actions: [
          PopupMenuButton<_NoteEditorAction>(
            tooltip: 'Más opciones',
            onSelected: (action) {
              switch (action) {
                case _NoteEditorAction.dictate:
                  unawaited(_toggleDictation());
                case _NoteEditorAction.attachments:
                  unawaited(_showAttachmentOptions());
                case _NoteEditorAction.organize:
                  unawaited(_editOrganization());
              }
            },
            itemBuilder: (context) => [
              PopupMenuItem(
                value: _NoteEditorAction.dictate,
                child: Row(
                  children: [
                    Icon(
                      _isDictating ? Icons.mic_off_outlined : Icons.mic_none,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        _isDictating ? 'Detener dictado' : 'Dictar nota',
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
              const PopupMenuItem(
                value: _NoteEditorAction.attachments,
                child: Row(
                  children: [
                    Icon(Icons.attach_file),
                    SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'Adjuntos y enlaces',
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
              const PopupMenuItem(
                value: _NoteEditorAction.organize,
                child: Row(
                  children: [
                    Icon(Icons.label_outline),
                    SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'Organizar nota',
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          IconButton(
            tooltip: 'Deshacer',
            onPressed: _contentController.hasUndo
                ? _contentController.undo
                : null,
            icon: const Icon(Icons.undo_rounded),
          ),
          IconButton(
            tooltip: 'Rehacer',
            onPressed: _contentController.hasRedo
                ? _contentController.redo
                : null,
            icon: const Icon(Icons.redo_rounded),
          ),
          if (existingNote != null)
            IconButton(
              tooltip: existingNote.isArchived ? 'Desarchivar' : 'Archivar',
              onPressed: _toggleArchive,
              icon: Icon(
                existingNote.isArchived
                    ? Icons.unarchive_outlined
                    : Icons.archive_outlined,
              ),
            ),
          if (existingNote != null)
            IconButton(
              tooltip: 'Eliminar nota',
              onPressed: _deleteNote,
              icon: const Icon(Icons.delete_outline),
            ),
          IconButton(
            tooltip: 'Guardar',
            onPressed: _isSaving ? null : () => _saveNote(closeAfterSave: true),
            icon: const Icon(Icons.check_rounded, color: AppColors.notes),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: SafeArea(
        top: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 12, 24, 8),
              child: TextField(
                controller: _titleController,
                textCapitalization: TextCapitalization.sentences,
                style: const TextStyle(
                  color: AppColors.textPrimary,
                  fontSize: 28,
                  fontWeight: FontWeight.w600,
                  height: 1.2,
                ),
                decoration: const InputDecoration(
                  hintText: 'Título de entrada',
                  hintStyle: TextStyle(color: AppColors.textSecondary),
                  border: InputBorder.none,
                  contentPadding: EdgeInsets.zero,
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Row(
                children: [
                  const Icon(Icons.circle, size: 8, color: AppColors.notes),
                  const SizedBox(width: 8),
                  Text(
                    existingNote?.isArchived == true
                        ? 'Archivada'
                        : 'Sin clasificar',
                    style: const TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 14,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Container(
                    width: 1,
                    height: 16,
                    color: AppColors.textSecondary.withValues(alpha: 0.3),
                  ),
                  const SizedBox(width: 12),
                  Text(
                    _saveStatus,
                    style: const TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            if (_attachments.isNotEmpty) _buildAttachments(),
            Expanded(
              child: QuillEditor(
                focusNode: _editorFocusNode,
                scrollController: _editorScrollController,
                controller: _contentController,
                config: QuillEditorConfig(
                  placeholder: 'Escribe una nota…',
                  padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
                  textCapitalization: TextCapitalization.sentences,
                  textSelectionThemeData: const TextSelectionThemeData(
                    cursorColor: AppColors.notes,
                    selectionColor: Color(0x66FF5500),
                    selectionHandleColor: AppColors.notes,
                  ),
                  onLaunchUrl: (url) => unawaited(_launchExternalLink(url)),
                ),
              ),
            ),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton.small(
        tooltip: _showFormattingPanel ? 'Ocultar formato' : 'Mostrar formato',
        backgroundColor: AppColors.notes,
        foregroundColor: Colors.white,
        onPressed: () {
          setState(() {
            _showFormattingPanel = !_showFormattingPanel;
          });
        },
        child: const Icon(Icons.text_fields_rounded),
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.endFloat,
      bottomNavigationBar: AnimatedSize(
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeInOut,
        child: _showFormattingPanel
            ? _buildFormattingPanel()
            : const SizedBox.shrink(),
      ),
    );
  }

  Widget _buildFormattingPanel() {
    final baseTheme = Theme.of(context);
    final toolbarTheme = baseTheme.copyWith(
      colorScheme: baseTheme.colorScheme.copyWith(
        primary: AppColors.notes,
        secondary: AppColors.brand,
        surface: AppColors.card,
      ),
      iconTheme: const IconThemeData(color: AppColors.textSecondary),
    );

    return SafeArea(
      top: false,
      child: Container(
        decoration: const BoxDecoration(
          color: AppColors.card,
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
              child: Row(
                children: [
                  const Icon(
                    Icons.auto_awesome,
                    color: AppColors.notes,
                    size: 17,
                  ),
                  const SizedBox(width: 8),
                  const Text(
                    'FORMATO',
                    style: TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.2,
                    ),
                  ),
                  const Spacer(),
                  Text(
                    _isSaving ? 'Guardando…' : _saveStatus,
                    style: const TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 11,
                    ),
                  ),
                ],
              ),
            ),
            Theme(
              data: toolbarTheme,
              child: QuillSimpleToolbar(
                controller: _contentController,
                config: QuillSimpleToolbarConfig(
                  multiRowsDisplay: true,
                  toolbarRunSpacing: 2,
                  toolbarSectionSpacing: 4,
                  color: AppColors.card,
                  sectionDividerColor: AppColors.textSecondary.withValues(
                    alpha: 0.16,
                  ),
                  iconTheme: const QuillIconTheme(
                    iconButtonSelectedData: IconButtonData(
                      color: AppColors.notes,
                      iconSize: 19,
                      splashRadius: 20,
                    ),
                    iconButtonUnselectedData: IconButtonData(
                      color: AppColors.textSecondary,
                      iconSize: 19,
                      splashRadius: 20,
                    ),
                  ),
                  showFontFamily: false,
                  showBoldButton: true,
                  showItalicButton: true,
                  showUnderLineButton: true,
                  showStrikeThrough: true,
                  showInlineCode: false,
                  showColorButton: false,
                  showBackgroundColorButton: false,
                  showClearFormat: false,
                  showAlignmentButtons: false,
                  showHeaderStyle: true,
                  showListNumbers: true,
                  showListBullets: true,
                  showListCheck: true,
                  showCodeBlock: false,
                  showQuote: false,
                  showIndent: false,
                  showLink: true,
                  showUndo: false,
                  showRedo: false,
                  showDirection: false,
                  showSearchButton: false,
                  showSubscript: false,
                  showSuperscript: false,
                ),
              ),
            ),
            _buildColorPalette(
              icon: Icons.format_color_text,
              tooltip: 'Color del texto',
              attribute: Attribute.color,
              colors: _textColors,
            ),
            _buildColorPalette(
              icon: Icons.format_color_fill,
              tooltip: 'Resaltado',
              attribute: Attribute.background,
              colors: _highlightColors,
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  Widget _buildAttachments() {
    return SizedBox(
      height: 54,
      child: ListView.separated(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        scrollDirection: Axis.horizontal,
        itemCount: _attachments.length,
        separatorBuilder: (context, index) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final attachment = _attachments[index];
          final icon = switch (attachment.type) {
            NoteAttachmentType.file => Icons.insert_drive_file_outlined,
            NoteAttachmentType.image => Icons.image_outlined,
            NoteAttachmentType.link => Icons.link,
          };
          return InputChip(
            avatar: Icon(icon, size: 18),
            label: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 150),
              child: Text(
                attachment.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            onPressed: () => unawaited(_openAttachment(attachment)),
            onDeleted: () => _removeAttachment(attachment),
          );
        },
      ),
    );
  }

  Widget _buildColorPalette({
    required IconData icon,
    required String tooltip,
    required Attribute attribute,
    required List<Color> colors,
  }) {
    return SizedBox(
      height: 42,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        children: [
          IconButton(
            tooltip: '$tooltip: quitar color',
            onPressed: () {
              _contentController.formatSelection(
                Attribute.clone(attribute, null),
              );
            },
            icon: Icon(icon, color: AppColors.textSecondary, size: 20),
          ),
          for (final color in colors)
            SizedBox(
              width: 38,
              child: IconButton(
                tooltip: tooltip,
                onPressed: () =>
                    _chooseColor(attribute: attribute, color: color),
                icon: Container(
                  width: 21,
                  height: 21,
                  decoration: BoxDecoration(
                    color: color,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.28),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

enum _NoteEditorAction { dictate, attachments, organize }

class _NoteOrganization {
  const _NoteOrganization({
    required this.category,
    required this.folder,
    required this.tags,
    required this.journalDate,
  });

  final String category;
  final String folder;
  final List<String> tags;
  final DateTime? journalDate;
}

class _NoteOrganizationDialog extends StatefulWidget {
  const _NoteOrganizationDialog({
    required this.category,
    required this.folder,
    required this.tags,
    required this.journalDate,
  });

  final String category;
  final String folder;
  final List<String> tags;
  final DateTime? journalDate;

  @override
  State<_NoteOrganizationDialog> createState() =>
      _NoteOrganizationDialogState();
}

class _NoteOrganizationDialogState extends State<_NoteOrganizationDialog> {
  late final TextEditingController _categoryController;
  late final TextEditingController _folderController;
  late final TextEditingController _tagsController;
  DateTime? _journalDate;

  @override
  void initState() {
    super.initState();
    _categoryController = TextEditingController(text: widget.category);
    _folderController = TextEditingController(text: widget.folder);
    _tagsController = TextEditingController(text: widget.tags.join(', '));
    _journalDate = widget.journalDate;
  }

  @override
  void dispose() {
    _categoryController.dispose();
    _folderController.dispose();
    _tagsController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: AppColors.card,
      title: const Text('Organizar nota'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _categoryController,
              decoration: const InputDecoration(labelText: 'Categoría'),
              textCapitalization: TextCapitalization.sentences,
            ),
            TextField(
              controller: _tagsController,
              decoration: const InputDecoration(
                labelText: 'Etiquetas',
                hintText: 'Separadas por comas',
              ),
              textCapitalization: TextCapitalization.none,
            ),
            TextField(
              controller: _folderController,
              decoration: const InputDecoration(labelText: 'Carpeta'),
              textCapitalization: TextCapitalization.sentences,
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: Text(
                    _journalDate == null
                        ? 'Sin entrada de diario'
                        : 'Diario: ${_formatJournalDate(_journalDate!)}',
                    style: const TextStyle(color: AppColors.textSecondary),
                  ),
                ),
                IconButton(
                  tooltip: 'Elegir fecha del diario',
                  onPressed: () async {
                    final date = await showDatePicker(
                      context: context,
                      initialDate: _journalDate ?? DateTime.now(),
                      firstDate: DateTime(2000),
                      lastDate: DateTime(2100),
                    );
                    if (date != null) {
                      setState(() {
                        _journalDate = DateTime(
                          date.year,
                          date.month,
                          date.day,
                        );
                      });
                    }
                  },
                  icon: const Icon(Icons.calendar_today_outlined),
                ),
                if (_journalDate != null)
                  IconButton(
                    tooltip: 'Quitar del diario',
                    onPressed: () => setState(() => _journalDate = null),
                    icon: const Icon(Icons.close),
                  ),
              ],
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: () {
            Navigator.pop(
              context,
              _NoteOrganization(
                category: _categoryController.text.trim(),
                folder: _folderController.text.trim(),
                tags: _tagsController.text
                    .split(',')
                    .map((tag) => tag.trim())
                    .where((tag) => tag.isNotEmpty)
                    .toSet()
                    .toList(),
                journalDate: _journalDate,
              ),
            );
          },
          child: const Text('Guardar'),
        ),
      ],
    );
  }
}

String _formatJournalDate(DateTime date) =>
    '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';

class _AddNoteLinkDialog extends StatefulWidget {
  const _AddNoteLinkDialog();

  @override
  State<_AddNoteLinkDialog> createState() => _AddNoteLinkDialogState();
}

class _AddNoteLinkDialogState extends State<_AddNoteLinkDialog> {
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _urlController = TextEditingController();
  String? _errorMessage;

  @override
  void dispose() {
    _nameController.dispose();
    _urlController.dispose();
    super.dispose();
  }

  void _saveLink() {
    final uri = Uri.tryParse(_urlController.text.trim());
    if (uri == null ||
        (uri.scheme != 'https' && uri.scheme != 'http') ||
        uri.host.isEmpty) {
      setState(() => _errorMessage = 'Ingresa una URL http o https válida.');
      return;
    }

    Navigator.pop(
      context,
      NoteAttachment(
        name: _nameController.text.trim().isEmpty
            ? uri.host
            : _nameController.text.trim(),
        location: uri.toString(),
        type: NoteAttachmentType.link,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: AppColors.card,
      title: const Text('Agregar enlace'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _nameController,
            decoration: const InputDecoration(labelText: 'Nombre'),
          ),
          TextField(
            controller: _urlController,
            keyboardType: TextInputType.url,
            decoration: InputDecoration(
              labelText: 'Dirección web',
              errorText: _errorMessage,
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        FilledButton(onPressed: _saveLink, child: const Text('Agregar')),
      ],
    );
  }
}
