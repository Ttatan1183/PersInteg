import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_quill/flutter_quill.dart';

import 'core/network/api_error_message.dart';
import 'core/router/app_router.dart'; // Importamos el router
import 'features/auth/presentation/session_controller.dart';
import 'core/theme/app_colors.dart';

void main() {
  runApp(const ProviderScope(child: PersIntegApp()));
}

class PersIntegApp extends ConsumerWidget {
  // Cambiamos a ConsumerWidget
  const PersIntegApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionControllerProvider);
    final theme = ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      scaffoldBackgroundColor: AppColors.background,
      inputDecorationTheme: const InputDecorationTheme(errorMaxLines: 3),
      colorScheme:
          ColorScheme.fromSeed(
            seedColor: AppColors.brand,
            brightness: Brightness.dark,
          ).copyWith(
            primary: AppColors.brand,
            secondary: AppColors.notes,
            surface: AppColors.background,
          ),
    );

    if (!session.isInitialized) {
      return MaterialApp(
        title: 'PersInteg',
        theme: theme,
        home: const Scaffold(body: Center(child: CircularProgressIndicator())),
      );
    }

    final initializationError = session.initializationError;
    if (initializationError != null) {
      return MaterialApp(
        title: 'PersInteg',
        theme: theme,
        home: Scaffold(
          body: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('No se pudo restaurar la sesión.'),
                const SizedBox(height: 12),
                Text(apiErrorMessage(initializationError)),
                const SizedBox(height: 12),
                FilledButton(
                  onPressed: () => unawaited(session.retryRestore()),
                  child: const Text('Reintentar'),
                ),
              ],
            ),
          ),
        ),
      );
    }

    // Obtenemos la configuración de GoRouter desde nuestro provider
    final router = ref.watch(goRouterProvider);

    // Cambiamos MaterialApp por MaterialApp.router
    return MaterialApp.router(
      title: 'PersInteg',
      debugShowCheckedModeBanner: false,
      theme: theme,
      locale: const Locale('es'),
      supportedLocales: const [Locale('es')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        FlutterQuillLocalizations.delegate,
      ],
      // Le pasamos la configuración de rutas
      routerConfig: router,
    );
  }
}
