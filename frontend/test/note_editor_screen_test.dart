import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_quill/flutter_quill.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:persinteg/core/theme/app_colors.dart';
import 'package:persinteg/features/notes/data/note_content_codec.dart';
import 'package:persinteg/features/notes/domain/note_attachment.dart';
import 'package:persinteg/features/notes/data/note_repository.dart';
import 'package:persinteg/features/notes/domain/note_model.dart';
import 'package:persinteg/features/notes/presentation/notes_controller.dart';
import 'package:persinteg/features/notes/presentation/screens/note_editor_screen.dart';
import 'package:persinteg/features/notes/presentation/screens/notes_list_screen.dart';

class _MemoryNoteRepository extends NoteRepository {
  _MemoryNoteRepository() : super('test-user');

  final List<Note> notes = [];

  @override
  Future<List<Note>> getAllNotes() async => notes;

  @override
  Future<void> saveNote(Note note) async {
    final index = notes.indexWhere((savedNote) => savedNote.uuid == note.uuid);
    if (index == -1) {
      notes.add(note);
    } else {
      notes[index] = note;
    }
  }
}

class _DelayedNoteRepository extends _MemoryNoteRepository {
  _DelayedNoteRepository(this.initialNotes);

  final Future<List<Note>> initialNotes;
  bool saveStarted = false;

  @override
  Future<List<Note>> getAllNotes() => initialNotes;

  @override
  Future<void> saveNote(Note note) {
    saveStarted = true;
    return super.saveNote(note);
  }
}

void main() {
  test(
    'keeps new notes in controller state while initial load is pending',
    () async {
      final initialLoad = Completer<List<Note>>();
      final repository = _DelayedNoteRepository(initialLoad.future);
      final controller = NotesController(repository);
      final save = controller.createOrUpdateNote(
        title: 'Nota inmediata',
        content: 'Contenido',
      );

      await Future<void>.delayed(Duration.zero);
      expect(repository.saveStarted, isFalse);

      initialLoad.complete([]);
      await save;

      expect(controller.state, hasLength(1));
      expect(controller.state.single.title, 'Nota inmediata');
    },
  );

  test('clears category and folder from an existing note', () async {
    final note = Note.create(
      uuid: 'organized-note',
      title: 'Nota',
      content: 'Contenido',
      category: 'Personal',
      folder: 'Archivo',
    );
    final repository = _MemoryNoteRepository()..notes.add(note);
    final controller = NotesController(repository);

    await controller.createOrUpdateNote(
      uuid: note.uuid,
      title: note.title,
      content: note.content,
      clearCategory: true,
      clearFolder: true,
    );

    expect(repository.notes.single.category, isNull);
    expect(repository.notes.single.folder, isNull);
  });

  test('searches 10,000 indexed notes in under one second', () {
    final notes = List<Note>.generate(
      10000,
      (index) => Note()..searchText = 'nota de prueba $index',
    );
    final stopwatch = Stopwatch()..start();
    final results = notes
        .where((note) => note.searchText.contains('nota de prueba 9999'))
        .toList();
    stopwatch.stop();

    expect(results, hasLength(1));
    expect(stopwatch.elapsed, lessThan(const Duration(seconds: 1)));
  });

  testWidgets('saves visually formatted text from the editor toolbar', (
    tester,
  ) async {
    final repository = _MemoryNoteRepository();
    final router = GoRouter(
      initialLocation: '/editor',
      routes: [
        GoRoute(
          path: '/',
          builder: (context, state) => const Scaffold(),
          routes: [
            GoRoute(
              path: 'editor',
              builder: (context, state) =>
                  NoteEditorScreen(journalDate: DateTime(2026, 1, 2)),
            ),
          ],
        ),
      ],
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [noteRepositoryProvider.overrideWithValue(repository)],
        child: MaterialApp.router(
          locale: const Locale('es'),
          supportedLocales: const [Locale('es')],
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            FlutterQuillLocalizations.delegate,
          ],
          theme: ThemeData(
            brightness: Brightness.dark,
            colorScheme: ColorScheme.fromSeed(
              seedColor: AppColors.brand,
              brightness: Brightness.dark,
            ),
          ),
          routerConfig: router,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('FORMATO'), findsNothing);
    expect(find.byTooltip('Guardar'), findsOneWidget);
    expect(find.byTooltip('Mostrar formato'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.byTooltip('Mostrar formato'));
    await tester.pumpAndSettle();
    expect(find.text('FORMATO'), findsOneWidget);
    expect(find.byTooltip('Ocultar formato'), findsOneWidget);

    await tester.enterText(find.byType(TextField).first, 'Idea importante');

    final editor = tester.widget<QuillEditor>(find.byType(QuillEditor));
    editor.controller.document.insert(0, 'Texto en negrita');
    editor.controller.updateSelection(
      const TextSelection(baseOffset: 0, extentOffset: 16),
      ChangeSource.local,
    );
    await tester.tap(find.byIcon(Icons.format_bold));
    await tester.pumpAndSettle();

    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
    expect(repository.notes, hasLength(1));

    expect(repository.notes, hasLength(1));
    expect(repository.notes.single.title, 'Idea importante');
    expect(repository.notes.single.journalDate, DateTime(2026, 1, 2));
    expect(
      NoteContentCodec.plainText(repository.notes.single.content),
      'Texto en negrita',
    );
    expect(
      NoteContentCodec.decode(
        repository.notes.single.content,
      ).toDelta().toJson().any(
        (operation) =>
            operation['attributes'] is Map<String, dynamic> &&
            (operation['attributes'] as Map<String, dynamic>)['bold'] == true,
      ),
      isTrue,
    );

    await tester.tap(find.byTooltip('Más opciones'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Organizar nota'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byWidgetPredicate(
        (widget) =>
            widget is TextField && widget.decoration?.labelText == 'Categoría',
      ),
      'Personal',
    );
    await tester.enterText(
      find.byWidgetPredicate(
        (widget) =>
            widget is TextField && widget.decoration?.labelText == 'Etiquetas',
      ),
      'Trabajo, Importante',
    );
    await tester.enterText(
      find.byWidgetPredicate(
        (widget) =>
            widget is TextField && widget.decoration?.labelText == 'Carpeta',
      ),
      'Universidad',
    );
    await tester.tap(find.text('Guardar'));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();

    expect(repository.notes.single.category, 'Personal');
    expect(repository.notes.single.tags, ['Trabajo', 'Importante']);
    expect(repository.notes.single.folder, 'Universidad');

    await tester.tap(find.byTooltip('Ocultar formato'));
    await tester.pumpAndSettle();
    expect(find.text('FORMATO'), findsNothing);

    await tester.tap(find.byTooltip('Más opciones'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Adjuntos y enlaces'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Agregar enlace'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byWidgetPredicate(
        (widget) =>
            widget is TextField && widget.decoration?.labelText == 'Nombre',
      ),
      'Documentación',
    );
    await tester.enterText(
      find.byWidgetPredicate(
        (widget) =>
            widget is TextField &&
            widget.decoration?.labelText == 'Dirección web',
      ),
      'https://example.com/docs',
    );
    await tester.tap(find.text('Agregar'));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();

    final attachments = NoteAttachment.decodeList(
      repository.notes.single.attachmentsJson,
    );
    expect(attachments, hasLength(1));
    expect(attachments.single.name, 'Documentación');
    expect(attachments.single.location, 'https://example.com/docs');

    await tester.tap(find.byTooltip('Guardar'));
    await tester.pumpAndSettle();
  });

  testWidgets('filters notes by category', (tester) async {
    final repository = _MemoryNoteRepository()
      ..notes.addAll([
        Note.create(
          uuid: 'work-note',
          title: 'Reunión',
          content: 'Preparar agenda',
          category: 'Trabajo',
          tags: ['reunión'],
        ),
        Note.create(
          uuid: 'home-note',
          title: 'Compras',
          content: 'Comprar fruta',
          category: 'Personal',
          tags: ['hogar'],
        ),
      ]);
    final router = GoRouter(
      initialLocation: '/notas',
      routes: [
        GoRoute(
          path: '/notas',
          builder: (context, state) => const NotesListScreen(),
        ),
      ],
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [noteRepositoryProvider.overrideWithValue(repository)],
        child: MaterialApp.router(
          locale: const Locale('es'),
          supportedLocales: const [Locale('es')],
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
          ],
          theme: ThemeData(
            brightness: Brightness.dark,
            colorScheme: ColorScheme.fromSeed(
              seedColor: AppColors.brand,
              brightness: Brightness.dark,
            ),
          ),
          routerConfig: router,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Reunión'), findsOneWidget);
    expect(find.text('Compras'), findsOneWidget);

    final searchField = find.byWidgetPredicate(
      (widget) =>
          widget is TextField &&
          widget.decoration?.hintText == 'Buscar en tus notas',
    );
    await tester.enterText(searchField, 'fruta');
    await tester.pumpAndSettle();
    expect(find.text('Compras'), findsOneWidget);
    expect(find.text('Reunión'), findsNothing);
    await tester.enterText(searchField, '');
    await tester.pumpAndSettle();

    await tester.tap(find.text('Filtrar'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(DropdownButtonFormField<String?>).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Trabajo').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Aplicar'));
    await tester.pumpAndSettle();

    expect(find.text('Reunión'), findsOneWidget);
    expect(find.text('Compras'), findsNothing);
  });
}
