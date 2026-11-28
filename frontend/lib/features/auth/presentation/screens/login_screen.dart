import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../../core/network/api_error_message.dart';
import '../../../../core/theme/app_colors.dart';
import '../auth_controller.dart'; // Importante: Asegúrate de que esta ruta sea correcta

// --- ESTADOS DE LA PANTALLA ---
enum AuthState { login, register }

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  // Estado inicial
  AuthState _currentState = AuthState.login;

  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _nameController = TextEditingController();
  final _formKey = GlobalKey<FormState>();

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    _nameController.dispose();
    super.dispose();
  }

  // --- LÓGICA DE TEXTOS DINÁMICOS SEGÚN EL ESTADO ---
  String get _title {
    switch (_currentState) {
      case AuthState.login:
        return 'Bienvenido de vuelta.';
      case AuthState.register:
        return 'Empieza hoy.';
    }
  }

  String get _subtitle {
    switch (_currentState) {
      case AuthState.login:
        return 'Tu espacio personal te espera.';
      case AuthState.register:
        return 'Crea tu cuenta en segundos.';
    }
  }

  String get _buttonText {
    switch (_currentState) {
      case AuthState.login:
        return 'Entrar';
      case AuthState.register:
        return 'Crear cuenta';
    }
  }

  @override
  Widget build(BuildContext context) {
    // 1. ESCUCHAR ERRORES Y NOTIFICAR AL USUARIO
    ref.listen<AsyncValue<void>>(authControllerProvider, (_, state) {
      state.whenOrNull(
        error: (error, _) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                apiErrorMessage(
                  error,
                  isLogin: _currentState == AuthState.login,
                ),
                style: GoogleFonts.outfit(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                ),
              ),
              backgroundColor: AppColors.error,
              behavior: SnackBarBehavior.floating,
            ),
          );
        },
      );
    });

    // 2. OBTENER EL ESTADO ACTUAL (para saber si está cargando)
    final authState = ref.watch(authControllerProvider);
    final isLoading = authState.isLoading;

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 40.0),
          child: Column(
            children: [
              _buildTopBrand(),
              const SizedBox(height: 48),
              Form(key: _formKey, child: _buildAuthCard(isLoading)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTopBrand() {
    return Column(
      children: [
        // Logo
        const Icon(Icons.hub, color: AppColors.brand, size: 48),
        const SizedBox(height: 16),
        // Nombre
        Text(
          'PersInteg',
          style: GoogleFonts.dmSerifDisplay(
            color: AppColors.textPrimary,
            fontSize: 36,
          ),
        ),
        const SizedBox(height: 8),
        // Eslogan V2
        Text(
          'TODO  ·  CONECTADO  ·  TUYO',
          style: GoogleFonts.spaceMono(
            color: AppColors.brand,
            fontSize: 10,
            letterSpacing: 2,
            fontWeight: FontWeight.bold,
          ),
        ),
      ],
    );
  }

  Widget _buildAuthCard(bool isLoading) {
    return Container(
      padding: const EdgeInsets.all(32),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: Colors.white.withValues(alpha: 0.05)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Textos dinámicos
          Text(
            _title,
            style: GoogleFonts.dmSerifDisplay(
              color: AppColors.textPrimary,
              fontSize: 28,
              height: 1.1,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            _subtitle,
            style: GoogleFonts.outfit(
              color: AppColors.textSecondary,
              fontSize: 14,
            ),
          ),
          const SizedBox(height: 32),

          // --- FORMULARIO DINÁMICO ---

          // Campo: Nombre (Solo en Registro)
          if (_currentState == AuthState.register) ...[
            _CustomInputField(
              label: 'NOMBRE',
              hint: 'Tu nombre completo',
              controller: _nameController,
              validator: (value) => value == null || value.trim().isEmpty
                  ? 'El nombre es obligatorio.'
                  : null,
            ),
            const SizedBox(height: 20),
          ],

          // Campo: Email (Siempre visible)
          _CustomInputField(
            label: 'EMAIL',
            hint: 'tu@email.com',
            controller: _emailController,
            validator: (value) {
              final email = value?.trim() ?? '';
              final emailPattern = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');
              return emailPattern.hasMatch(email)
                  ? null
                  : 'Correo electrónico inválido.';
            },
          ),
          const SizedBox(height: 20),

          // Campo: Contraseña (Oculto en Recuperar)
          _CustomInputField(
            label: 'CONTRASEÑA',
            hint: '••••••••',
            controller: _passwordController,
            isPassword: true,
            validator: (value) => (value?.length ?? 0) >= 8
                ? null
                : 'La contraseña debe tener al menos 8 caracteres.',
          ),
          const SizedBox(height: 32),

          // Botón Principal
          _buildGradientButton(isLoading),
          const SizedBox(height: 24),

          // Links Inferiores
          _buildBottomAction(),
        ],
      ),
    );
  }

  Widget _buildGradientButton(bool isLoading) {
    return Container(
      width: double.infinity,
      height: 56,
      decoration: BoxDecoration(
        gradient: isLoading ? null : AppColors.primaryGradient,
        color: isLoading ? AppColors.inputFill : null,
        borderRadius: BorderRadius.circular(12),
      ),
      child: ElevatedButton(
        style: ElevatedButton.styleFrom(
          backgroundColor: Colors.transparent,
          shadowColor: Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
        onPressed: isLoading
            ? null
            : () async {
                if (!_formKey.currentState!.validate()) {
                  return;
                }
                final isLogin = _currentState == AuthState.login;

                // Llamada a nuestro controlador Riverpod
                final success = await ref
                    .read(authControllerProvider.notifier)
                    .authenticate(
                      email: _emailController.text.trim(),
                      password: _passwordController.text.trim(),
                      name: _nameController.text.trim(),
                      isLogin: isLogin,
                    );

                if (success) {
                  if (!mounted) return;
                  context.go('/hoy');
                }
              },
        child: isLoading
            ? const SizedBox(
                width: 24,
                height: 24,
                child: CircularProgressIndicator(
                  color: AppColors.brand,
                  strokeWidth: 3,
                ),
              )
            : Text(
                _buttonText,
                style: GoogleFonts.outfit(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
      ),
    );
  }

  Widget _buildBottomAction() {
    final isLogin = _currentState == AuthState.login;
    return Center(
      child: GestureDetector(
        onTap: () => setState(
          () => _currentState = isLogin ? AuthState.register : AuthState.login,
        ),
        child: RichText(
          text: TextSpan(
            style: GoogleFonts.outfit(
              color: AppColors.textSecondary,
              fontSize: 14,
            ),
            children: [
              TextSpan(
                text: isLogin ? '¿Primera vez? ' : '¿Ya tienes cuenta? ',
              ),
              TextSpan(
                text: isLogin ? 'Crea tu cuenta' : 'Entra aquí',
                style: const TextStyle(
                  color: AppColors.brand,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// --- COMPONENTE REUTILIZABLE: INPUT OPTIMIZADO ---
class _CustomInputField extends StatelessWidget {
  final String label;
  final String hint;
  final TextEditingController controller;
  final bool isPassword;
  final String? Function(String?)? validator;

  const _CustomInputField({
    required this.label,
    required this.hint,
    required this.controller,
    this.isPassword = false,
    this.validator,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: GoogleFonts.spaceMono(
            color: AppColors.textSecondary,
            fontSize: 10,
            fontWeight: FontWeight.bold,
            letterSpacing: 1.5,
          ),
        ),
        const SizedBox(height: 8),
        TextFormField(
          controller: controller,
          obscureText: isPassword,
          validator: validator,
          style: GoogleFonts.outfit(color: AppColors.textPrimary),
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: GoogleFonts.outfit(
              color: AppColors.textSecondary.withValues(alpha: 0.5),
            ),
            filled: true,
            fillColor: AppColors.inputFill,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide.none,
            ),
            contentPadding: const EdgeInsets.all(16),
          ),
        ),
      ],
    );
  }
}
