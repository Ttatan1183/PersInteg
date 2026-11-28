import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_quill/flutter_quill.dart';

import 'core/router/app_router.dart'; // Importamos el router
import 'core/theme/app_colors.dart';

void main() {
  runApp(const ProviderScope(child: PersIntegApp()));
}

class PersIntegApp extends ConsumerWidget {
  // Cambiamos a ConsumerWidget
  const PersIntegApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Obtenemos la configuración de GoRouter desde nuestro provider
    final router = ref.watch(goRouterProvider);

    // Cambiamos MaterialApp por MaterialApp.router
    return MaterialApp.router(
      title: 'PersInteg',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        scaffoldBackgroundColor: AppColors.background,
        colorScheme:
            ColorScheme.fromSeed(
              seedColor: AppColors.brand,
              brightness: Brightness.dark,
            ).copyWith(
              primary: AppColors.brand,
              secondary: AppColors.notes,
              surface: AppColors.background,
            ),
      ),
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
