import 'package:flutter/material.dart';
import 'dart:async';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart' hide AuthState;

import '../../../config/router/app_router.dart';
import '../../../controllers/auth_controller.dart';

import '../../auth/widgets/password_field.dart';
import '../../widgets/app_snack.dart';

/// Pantalla combinada de inicio de sesión y registro.
class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key, this.registerInicial = false});

  /// Si es true, la pantalla abre directamente en modo registro.
  final bool registerInicial;

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  static const _unimetBlue = Color(0xFF003A70);
  static const _dominio = '@correo.unimet.edu.ve';

  final _formKey = GlobalKey<FormState>();

  final _nombreCtrl = TextEditingController();
  final _apellidoCtrl = TextEditingController();
  final _empresaCtrl = TextEditingController();
  final _tipoEmpresaCtrl = TextEditingController();
  final _telefonoCtrl = TextEditingController();
  final _fechaCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  final _confirmCtrl = TextEditingController();

  final _emailFocus = FocusNode();
  final _passwordFocus = FocusNode();
  final _confirmFocus = FocusNode();
  Timer? _focusRetryTimer;

  late bool _esRegistro;
  bool _esEmpresa = false;
  String? _passwordError;
  String? _confirmPasswordError;
  DateTime? _fechaNacimiento;

  @override
  void initState() {
    super.initState();
    _esRegistro = widget.registerInicial;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) ref.read(authControllerProvider.notifier).clearError();
    });
  }

  @override
  void dispose() {
    _nombreCtrl.dispose();
    _apellidoCtrl.dispose();
    _empresaCtrl.dispose();
    _tipoEmpresaCtrl.dispose();
    _telefonoCtrl.dispose();
    _fechaCtrl.dispose();
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    _confirmCtrl.dispose();
    _emailFocus.dispose();
    _passwordFocus.dispose();
    _confirmFocus.dispose();
    super.dispose();
  }

  void _snack(String message) {
    AppSnack.error(context, message);
  }

  void _cambiarModo(bool registro) {
    setState(() => _esRegistro = registro);
    _formKey.currentState?.reset();
    ref.read(authControllerProvider.notifier).clearError();
  }

  String? _validarCorreo(String? v) {
    final value = (v ?? '').trim().toLowerCase();
    if (value.isEmpty) return 'Ingresa tu correo';
    if (!RegExp(r'^[\w\.\-\+]+@[\w\.\-]+\.\w+$').hasMatch(value)) {
      return 'El formato del correo no es válido';
    }
    final soloUnimet = !(_esRegistro && _esEmpresa);
    if (soloUnimet && !value.endsWith(_dominio)) {
      return 'Solo se permiten correos $_dominio';
    }
    return null;
  }

  String? _validarPasswordRegistro(String? v) {
    if (v == null || v.isEmpty) return 'Ingresa una contraseña';
    if (v.length < 8) return 'Mínimo 8 caracteres';
    if (!RegExp(r'[A-Z]').hasMatch(v)) return 'Incluye una mayúscula';
    if (!RegExp(r'[a-z]').hasMatch(v)) return 'Incluye una minúscula';
    if (!RegExp(r'\d').hasMatch(v)) return 'Incluye un número';
    return null;
  }

  Future<void> _elegirFecha() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate:
          _fechaNacimiento ?? DateTime(now.year - 18, now.month, now.day),
      firstDate: DateTime(1940),
      lastDate: now,
      helpText: 'Fecha de nacimiento',
    );
    if (picked == null) return;
    final d = picked.day.toString().padLeft(2, '0');
    final m = picked.month.toString().padLeft(2, '0');
    setState(() {
      _fechaNacimiento = picked;
      _fechaCtrl.text = '$d/$m/${picked.year}';
    });
  }

  String? get _fechaIso {
    final f = _fechaNacimiento;
    if (f == null) return null;
    final m = f.month.toString().padLeft(2, '0');
    final d = f.day.toString().padLeft(2, '0');
    return '${f.year}-$m-$d';
  }

  Future<void> _submit() async {
    if (ref.read(authControllerProvider).status == AuthStatus.loading) return;
    if (!_formKey.currentState!.validate()) return;
    HapticFeedback.lightImpact();
    // No cerrar el teclado aquí: si el login falla, el campo de
    // contraseña debería seguir accesible. Solo cerrarlo si el foco
    // está en otro campo (verificar que el foco no esté en la contraseña).
    if (!_passwordFocus.hasFocus) {
      FocusScope.of(context).unfocus();
    }

    final notifier = ref.read(authControllerProvider.notifier);

    if (_esRegistro) {
      await notifier.signUp(
        email: _emailCtrl.text.trim(),
        password: _passwordCtrl.text,
        nombre: _esEmpresa ? _empresaCtrl.text.trim() : _nombreCtrl.text.trim(),
        apellido: _esEmpresa ? null : _apellidoCtrl.text.trim(),
        fechaNacimiento: _esEmpresa ? null : _fechaIso,
        tipoCuenta: _esEmpresa ? 'empresa' : 'estudiante',
        tipoEmpresa: _esEmpresa ? _tipoEmpresaCtrl.text.trim() : null,
        telefono: _esEmpresa ? _telefonoCtrl.text.trim() : null,
      );
    } else {
      await notifier.signIn(
        email: _emailCtrl.text.trim(),
        password: _passwordCtrl.text,
      );
    }

    if (!mounted) return;
    final formState = ref.read(authControllerProvider);

    if (formState.status == AuthStatus.success) {
      notifier.clearError();
      final user = Supabase.instance.client.auth.currentUser;
      if (user != null) {
        context.go(AppRoutes.home);
      } else {
        _snack('Cuenta creada. Revisa tu correo para confirmarla.');
        _cambiarModo(false);
      }
    } else if (formState.status == AuthStatus.error) {
      // Mostrar el error como texto fijo debajo del campo, sin Snack ni
      // limpiar el contenido del campo.
      _passwordError = formState.errorMessage ?? 'Ocurrió un error. Intenta de nuevo.';
      if (_esRegistro) {
        _confirmPasswordError = _passwordError;
      }
      // No borrar ni deshabilitar el campo, no crear nueva Key ni resetear el Form.
      // Solo mantener el foco y el cursor al final.
      _passwordFocus.requestFocus();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && !_passwordFocus.hasFocus) {
          _passwordFocus.requestFocus();
        }
      });
      if (!_passwordFocus.hasFocus) {
        _focusRetryTimer?.cancel();
        _focusRetryTimer = Timer(const Duration(milliseconds: 50), () {
          if (mounted && !_passwordFocus.hasFocus) {
            _passwordFocus.requestFocus();
          }
        });
      }
    }
  }

  Future<void> _forgotPassword() async {
    final email = _emailCtrl.text.trim();
    if (_validarCorreo(email) != null) {
      _snack('Escribe primero tu correo');
      _emailFocus.requestFocus();
      return;
    }

    final notifier = ref.read(authControllerProvider.notifier);
    await notifier.resetPassword(email);
    if (!mounted) return;

    final state = ref.read(authControllerProvider);
    final message = state.status == AuthStatus.error
        ? (state.errorMessage ?? 'No se pudo enviar el correo')
        : 'Si el correo existe, te enviamos un enlace para restablecerla.';
    notifier.clearError();
    _snack(message);
  }

  @override
  Widget build(BuildContext context) {
    final formState = ref.watch(authControllerProvider);
    final cs = Theme.of(context).colorScheme;
    final isLoading = formState.status == AuthStatus.loading;

    return Scaffold(
        appBar: AppBar(),
        body: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            child: Form(
              key: _formKey,
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const SizedBox(height: 8),
                    Text(
                      _esRegistro ? 'Crear cuenta' : 'Iniciar sesión',
                      style: Theme.of(context)
                          .textTheme
                          .headlineMedium
                          ?.copyWith(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      _esRegistro
                          ? (_esEmpresa
                              ? 'Regístrate como empresa'
                              : 'Regístrate con tu correo $_dominio')
                          : 'Ingresa con tu correo y contraseña',
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            color: cs.onSurfaceVariant,
                          ),
                    ),
                    const SizedBox(height: 24),
                    if (_esRegistro) ...[
                      SegmentedButton<bool>(
                        segments: const [
                          ButtonSegment<bool>(
                            value: false,
                            label: Text('Estudiante'),
                            icon: Icon(Icons.school_outlined),
                          ),
                          ButtonSegment<bool>(
                            value: true,
                            label: Text('Empresa'),
                            icon: Icon(Icons.business_outlined),
                          ),
                        ],
                        selected: {_esEmpresa},
                        onSelectionChanged: (s) =>
                            setState(() => _esEmpresa = s.first),
                      ),
                      const SizedBox(height: 20),
                      if (_esEmpresa) ...[
                        TextFormField(
                          controller: _empresaCtrl,
                          textInputAction: TextInputAction.next,
                          textCapitalization: TextCapitalization.words,
                          validator: (v) => (v == null || v.trim().length < 2)
                              ? 'Ingresa el nombre de la empresa'
                              : null,
                          decoration: const InputDecoration(
                            labelText: 'Nombre de la empresa',
                            prefixIcon: Icon(Icons.business_outlined),
                          ),
                        ),
                        const SizedBox(height: 16),
                        TextFormField(
                          controller: _tipoEmpresaCtrl,
                          textInputAction: TextInputAction.next,
                          decoration: const InputDecoration(
                            labelText: 'Tipo de empresa (opcional)',
                            prefixIcon: Icon(Icons.category_outlined),
                          ),
                        ),
                        const SizedBox(height: 16),
                        TextFormField(
                          controller: _telefonoCtrl,
                          keyboardType: TextInputType.phone,
                          textInputAction: TextInputAction.next,
                          decoration: const InputDecoration(
                            labelText: 'Teléfono (opcional)',
                            prefixIcon: Icon(Icons.phone_outlined),
                          ),
                        ),
                      ] else ...[
                        TextFormField(
                          controller: _nombreCtrl,
                          textInputAction: TextInputAction.next,
                          textCapitalization: TextCapitalization.words,
                          validator: (v) => (v == null || v.trim().length < 2)
                              ? 'Ingresa tu nombre'
                              : null,
                          decoration: const InputDecoration(
                            labelText: 'Nombre',
                            prefixIcon: Icon(Icons.person_outline),
                          ),
                        ),
                        const SizedBox(height: 16),
                        TextFormField(
                          controller: _apellidoCtrl,
                          textInputAction: TextInputAction.next,
                          textCapitalization: TextCapitalization.words,
                          validator: (v) => (v == null || v.trim().length < 2)
                              ? 'Ingresa tu apellido'
                              : null,
                          decoration: const InputDecoration(
                            labelText: 'Apellido',
                            prefixIcon: Icon(Icons.person_outline),
                          ),
                        ),
                        const SizedBox(height: 16),
                        TextFormField(
                          controller: _fechaCtrl,
                          readOnly: true,
                          onTap: _elegirFecha,
                          validator: (v) => (v == null || v.isEmpty)
                              ? 'Selecciona tu fecha de nacimiento'
                              : null,
                          decoration: const InputDecoration(
                            labelText: 'Fecha de nacimiento',
                            prefixIcon: Icon(Icons.cake_outlined),
                            suffixIcon: Icon(Icons.calendar_today_outlined),
                          ),
                        ),
                      ],
                      const SizedBox(height: 16),
                    ],
                    TextFormField(
                      controller: _emailCtrl,
                      focusNode: _emailFocus,
                      keyboardType: TextInputType.emailAddress,
                      textInputAction: TextInputAction.next,
                      autofillHints: const [AutofillHints.email],
                      validator: _validarCorreo,
                      onFieldSubmitted: (_) => _passwordFocus.requestFocus(),
                      decoration: InputDecoration(
                        labelText: (_esRegistro && _esEmpresa)
                            ? 'Correo de la empresa'
                            : 'Correo universitario',
                        prefixIcon: const Icon(Icons.email_outlined),
                      ),
                    ),
                    const SizedBox(height: 16),
                    PasswordField(
                      controller: _passwordCtrl,
                      label: 'Contraseña',
                      focusNode: _passwordFocus,
                      validator: _esRegistro
                          ? _validarPasswordRegistro
                          : (v) => (v == null || v.isEmpty)
                              ? 'Ingresa tu contraseña'
                              : null,
                      textInputAction: _esRegistro
                          ? TextInputAction.next
                          : TextInputAction.done,
                      autofillHints: null,
                      onFieldSubmitted: (_) {
                        if (_esRegistro) {
                          _confirmFocus.requestFocus();
                        } else {
                          _submit();
                        }
                      },
                      errorText: _passwordError,
                    ),
                    if (_esRegistro) ...[
                                          const SizedBox(height: 16),
                                          PasswordField(
                                            controller: _confirmCtrl,
                                            label: 'Confirmar contraseña',
                                            focusNode: _confirmFocus,
                                            validator: (v) {
                                              if (v == null || v.isEmpty) {
                                                return 'Confirma tu contraseña';
                                              }
                                              if (v != _passwordCtrl.text) {
                                                return 'Las contraseñas no coinciden';
                                              }
                                              return null;
                                            },
                                            textInputAction: TextInputAction.done,
                                            autofillHints: null,
                                            onFieldSubmitted: (_) => _submit(),
                                            errorText: _confirmPasswordError,
                                          ),
                                          const SizedBox(height: 24),
                                        ] else
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton(
                          onPressed: isLoading ? null : _forgotPassword,
                          child: const Text('¿Olvidaste tu contraseña?'),
                        ),
                      ),
                    ElevatedButton(
                      onPressed: isLoading ? null : _submit,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _unimetBlue,
                        foregroundColor: Colors.white,
                        minimumSize: const Size.fromHeight(52),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      child: isLoading
                          ? const SizedBox(
                              height: 22,
                              width: 22,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.5,
                                color: Colors.white,
                              ),
                            )
                          : Text(
                              _esRegistro ? 'Registrarme' : 'Entrar',
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                                color: Colors.white,
                              ),
                            ),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(_esRegistro
                            ? '¿Ya tienes cuenta?'
                            : '¿No tienes cuenta?'),
                        TextButton(
                          onPressed: isLoading
                              ? null
                              : () => _cambiarModo(!_esRegistro),
                          child: Text(
                              _esRegistro ? 'Inicia sesión' : 'Regístrate'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ));
  }
}
