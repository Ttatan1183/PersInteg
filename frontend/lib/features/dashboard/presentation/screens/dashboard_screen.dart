import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/theme/app_colors.dart';
import 'package:go_router/go_router.dart';
import '../../../../features/auth/presentation/auth_controller.dart';
import '../../../../core/network/api_error_message.dart';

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
          IconButton(
            tooltip: 'Eliminar cuenta',
            icon: const Icon(Icons.delete_forever, color: AppColors.error),
            onPressed: () => _confirmDeleteAccount(context, ref),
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

  Future<void> _confirmDeleteAccount(
    BuildContext context,
    WidgetRef ref,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Eliminar cuenta'),
        content: const Text(
          'Esta acción eliminará tu cuenta y los datos locales de este usuario. '
          'No se puede deshacer.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Eliminar cuenta'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) {
      return;
    }

    try {
      await ref.read(authControllerProvider.notifier).deleteAccount();
    } on Object catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(apiErrorMessage(error))));
      }
    }
  }
}
