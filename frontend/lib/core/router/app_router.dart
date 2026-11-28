import 'package:go_router/go_router.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/widgets.dart';

import '../../features/auth/presentation/screens/login_screen.dart';
// Importamos tu Dashboard original
import '../../features/dashboard/presentation/screens/dashboard_screen.dart';
import '../../features/notes/presentation/screens/notes_list_screen.dart';
import '../../features/notes/presentation/screens/note_editor_screen.dart';
import '../../features/notes/domain/note_model.dart';
import '../../features/calendar/domain/calendar_event.dart';
import '../../features/calendar/presentation/screens/calendar_event_editor_screen.dart';
import '../../features/calendar/presentation/screens/calendar_screen.dart';
import '../../features/projects/presentation/screens/project_detail_screen.dart';
import '../../features/projects/presentation/screens/project_task_editor_screen.dart';
import '../../features/projects/presentation/screens/projects_screen.dart';
import '../../features/auth/presentation/session_controller.dart';
import '../layout/main_layout.dart';

String? sessionRedirect({
  required String location,
  required bool isAuthenticated,
}) {
  if (!isAuthenticated) {
    return location == '/login' ? null : '/login';
  }
  if (location == '/login' || location == '/') {
    return '/hoy';
  }
  return null;
}

final goRouterProvider = Provider<GoRouter>((ref) {
  final session = ref.read(sessionControllerProvider);
  return GoRouter(
    initialLocation: '/login',
    refreshListenable: session,
    redirect: (context, state) => sessionRedirect(
      location: state.matchedLocation,
      isAuthenticated: session.isAuthenticated,
    ),
    routes: [
      GoRoute(path: '/', builder: (context, state) => const SizedBox.shrink()),

      GoRoute(
        path: '/login',
        name: 'login',
        builder: (context, state) => const LoginScreen(),
      ),

      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) {
          return MainLayout(navigationShell: navigationShell);
        },
        branches: [
          // RAMA 0: HOY (DASHBOARD)
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/hoy',
                // Conectamos tu pantalla de Ecosistema Activo aquí
                builder: (context, state) => const DashboardScreen(),
              ),
            ],
          ),

          // RAMA 1: NOTAS
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/notas',
                builder: (context, state) => const NotesListScreen(),
                routes: [
                  GoRoute(
                    path: 'editor',
                    builder: (context, state) {
                      final extra = state.extra;
                      return NoteEditorScreen(
                        existingNote: extra is Note ? extra : null,
                        journalDate: extra is DateTime ? extra : null,
                      );
                    },
                  ),
                ],
              ),
            ],
          ),

          // RAMA 2: CALENDARIO
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/agenda',
                builder: (context, state) => const CalendarScreen(),
                routes: [
                  GoRoute(
                    path: 'evento',
                    builder: (context, state) {
                      final extra = state.extra;
                      return CalendarEventEditorScreen(
                        existingEvent: extra is CalendarEvent ? extra : null,
                        initialDate: extra is DateTime ? extra : null,
                      );
                    },
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/proyectos',
                builder: (context, state) => const ProjectsScreen(),
                routes: [
                  GoRoute(
                    path: ':projectUuid',
                    builder: (context, state) => ProjectDetailScreen(
                      projectUuid: state.pathParameters['projectUuid']!,
                    ),
                    routes: [
                      GoRoute(
                        path: 'tarea',
                        builder: (context, state) {
                          final args = state.extra;
                          return ProjectTaskEditorScreen(
                            projectUuid: state.pathParameters['projectUuid']!,
                            args: args is ProjectTaskEditorArgs
                                ? args
                                : const ProjectTaskEditorArgs(),
                          );
                        },
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    ],
  );
});
