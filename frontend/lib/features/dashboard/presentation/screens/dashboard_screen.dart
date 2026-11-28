import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/theme/app_colors.dart';
import 'package:go_router/go_router.dart';
import '../../../../features/auth/presentation/auth_controller.dart';

class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        elevation: 0,
        title: Text(
          'PersInteg',
          style: GoogleFonts.dmSerifDisplay(color: AppColors.textPrimary),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.logout, color: AppColors.textSecondary),
            onPressed: () async {
              // 1. Borramos el token nativo
              await ref.read(authControllerProvider.notifier).logout();

              // 2. Redirigimos al login de forma segura
              if (context.mounted) {
                context.go('/login');
              }
            },
          ),
        ],
      ),
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(
              Icons.dashboard_customize_outlined,
              color: AppColors.brand,
              size: 64,
            ),
            const SizedBox(height: 24),
            Text(
              'Ecosistema Activo',
              style: GoogleFonts.dmSerifDisplay(
                color: AppColors.textPrimary,
                fontSize: 32,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'Módulos disponibles: Notas, Calendario\ny Proyectos.',
              textAlign: TextAlign.center,
              style: GoogleFonts.outfit(
                color: AppColors.textSecondary,
                fontSize: 16,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
