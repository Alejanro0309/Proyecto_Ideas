import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../controllers/auth_controller.dart';
import '../../controllers/perfil_estudiante_controller.dart';
import '../../controllers/providers.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/perfil_errores.dart';
import '../../core/utils/perfil_validadores.dart';
import '../../models/perfil_estudiante.dart';
import '../widgets/rumbo_logo.dart';
import 'widgets/barra_progreso_perfil.dart';
import 'widgets/campo_carrera.dart';
import 'widgets/campo_ciudad.dart';
import 'widgets/campo_fecha_nacimiento.dart';
import 'widgets/campo_perfil.dart';
import 'widgets/campo_texto_perfil.dart';
import 'widgets/select_perfil.dart';
import 'widgets/selector_habilidades.dart';

/// Si algún día se quiere permitir saltar el onboarding, basta cambiar esto.
const bool kOnboardingObligatorio = true;

const String kUniversidadFija = 'Universidad Metropolitana';

/// Página "Completa tu perfil": 7 preguntas en una sola pantalla.
///
/// Se muestra después de escanear el carnet y antes de entrar al panel.
class CompletarPerfilScreen extends ConsumerStatefulWidget {
  const CompletarPerfilScreen({super.key});

  @override
  ConsumerState<CompletarPerfilScreen> createState() =>
      _CompletarPerfilScreenState();
}

class _CompletarPerfilScreenState extends ConsumerState<CompletarPerfilScreen> {
  final _telefonoCtrl = TextEditingController();
  final _ciudadCtrl = TextEditingController();

  /// Se crean una sola vez (nunca en build) y se liberan en dispose.
  final _telefonoFocus = FocusNode();

  int? _trimestre;
  DateTime? _fechaNacimiento;
  Carrera? _carrera;
  Disponibilidad? _disponibilidad;
  List<HabilidadPerfil> _habilidades = [];

  bool _guardando = false;
  bool _listo = false;
  bool _validado = false; // solo muestra errores tras el primer intento
  String? _errorServidor;

  bool _precargado = false;

  @override
  void initState() {
    super.initState();
    _aplicarPerfil(ref.read(perfilEstudianteProvider).valueOrNull);
  }

  /// Si el servidor ya tiene datos, se precargan (una sola vez).
  void _aplicarPerfil(PerfilEstudiante? p) {
    if (_precargado || p == null) return;
    _precargado = true;
    _telefonoCtrl.text = p.telefono ?? '';
    _ciudadCtrl.text = p.ciudad ?? '';
    _fechaNacimiento = p.fechaNacimiento;
    // El trimestre NUNCA se precarga: el onboarding empieza vacío y el
    // estudiante lo elige. Un valor guardado no cuenta como completado.
    _trimestre = null;
    _disponibilidad = Disponibilidad.desdeCodigo(p.disponibilidad);
    _habilidades = List<HabilidadPerfil>.from(p.habilidades);
  }

  @override
  void dispose() {
    _telefonoCtrl.dispose();
    _ciudadCtrl.dispose();
    _telefonoFocus.dispose();
    super.dispose();
  }

  // ── Validación por campo ──────────────────────────────────────────────
  String? get _errorTelefono => PerfilValidadores.telefono(_telefonoCtrl.text);
  String? get _errorFecha =>
      PerfilValidadores.fechaNacimiento(_fechaNacimiento);
  String? get _errorTrimestre => PerfilValidadores.trimestre(_trimestre);
  String? get _errorCarrera => _carrera == null ? 'Elige tu carrera.' : null;
  String? get _errorCiudad => PerfilValidadores.ciudad(_ciudadCtrl.text);
  String? get _errorHabilidades => _habilidades.isEmpty
      ? 'Elige al menos una habilidad.'
      : (_habilidades.length > 5 ? 'Elige entre 1 y 5 habilidades.' : null);
  String? get _errorDisponibilidad =>
      _disponibilidad == null ? 'Elige cuánto tiempo puedes dedicar.' : null;

  /// Campos válidos de los 7 (para el indicador y para activar "Continuar").
  int get _completadas {
    var n = 0;
    if (_errorTelefono == null) n++;
    if (_errorFecha == null) n++;
    if (_errorTrimestre == null) n++;
    if (_errorCarrera == null) n++;
    if (_errorCiudad == null) n++;
    if (_errorHabilidades == null) n++;
    if (_errorDisponibilidad == null) n++;
    return n;
  }

  bool get _todoValido => _completadas == 7;

  @override
  Widget build(BuildContext context) {
    final carrerasAsync = ref.watch(carrerasProvider);
    final habilidadesAsync = ref.watch(habilidadesPerfilProvider);
    final perfilAsync = ref.watch(perfilEstudianteProvider);

    // Mientras el perfil se resuelve no se muestra el formulario: así la
    // precarga nunca compite con el primer frame (p. ej. al hacer F5).
    if (perfilAsync.isLoading) {
      return const Scaffold(
        backgroundColor: AppColors.cream,
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircularProgressIndicator(color: AppColors.orange),
              SizedBox(height: 14),
              Text(
                'Cargando tu perfil...',
                style: TextStyle(color: AppColors.inkMuted, fontSize: 14),
              ),
            ],
          ),
        ),
      );
    }

    // Con el perfil ya resuelto, la precarga es síncrona y sin carreras.
    if (!_precargado) _aplicarPerfil(perfilAsync.valueOrNull);

    return Scaffold(
      backgroundColor: AppColors.cream,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 24, 20, 32),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Center(child: RumboLogo()),
                  const SizedBox(height: 16),
                  const Text(
                    'Un último paso',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 26,
                      fontWeight: FontWeight.w800,
                      color: AppColors.navy900,
                    ),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Cuéntanos un poco más para mostrarte retos que encajen '
                    'contigo. Tarda un minuto.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 14,
                      color: AppColors.inkMuted,
                    ),
                  ),
                  const SizedBox(height: 20),
                  _tarjeta(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text(
                              'Tu progreso',
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w800,
                                color: AppColors.navy900,
                              ),
                            ),
                            Flexible(
                              child: Text(
                                '$_completadas de 7 completadas',
                                textAlign: TextAlign.end,
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.orange,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        BarraProgresoPerfil(
                          valor: (_completadas * 100 ~/ 7),
                          mostrarSinPorcentaje: true,
                        ),
                        if (_errorServidor != null) ...[
                          const SizedBox(height: 16),
                          _AvisoError(mensaje: _errorServidor!),
                        ],
                        const SizedBox(height: 20),

                        // 1. Teléfono
                        CampoPerfil(
                          etiqueta: 'Teléfono',
                          requerido: true,
                          ayuda: 'Ej.: 0412 1234567',
                          error: _validado ? _errorTelefono : null,
                          child: CampoTextoPerfil(
                            controller: _telefonoCtrl,
                            focusNode: _telefonoFocus,
                            keyboardType: TextInputType.phone,
                            inputFormatters: [
                              FilteringTextInputFormatter.allow(
                                RegExp(r'[0-9 +\-()]'),
                              ),
                            ],
                            textInputAction: TextInputAction.next,
                            onChanged: (_) => setState(() {}),
                          ),
                        ),
                        const SizedBox(height: 18),

                        // 2. Fecha de nacimiento
                        CampoPerfil(
                          etiqueta: 'Fecha de nacimiento',
                          requerido: true,
                          ayuda: 'Debes tener entre 16 y 27 años.',
                          error: _validado ? _errorFecha : null,
                          child: CampoFechaNacimiento(
                            valor: _fechaNacimiento,
                            onChanged: (f) =>
                                setState(() => _fechaNacimiento = f),
                          ),
                        ),
                        const SizedBox(height: 18),

                        // 3. Trimestre
                        CampoPerfil(
                          etiqueta: 'Trimestre',
                          requerido: true,
                          ayuda: '¿En qué trimestre vas? (de 1 a 14)',
                          error: _validado ? _errorTrimestre : null,
                          child: SelectPerfil<int>(
                            valor: _trimestre,
                            opciones: [
                              for (var i = 1; i <= 14; i++) i,
                            ],
                            labelOf: (v) => 'Trimestre $v',
                            onChanged: (v) => setState(() => _trimestre = v),
                            hint: 'Elige tu trimestre',
                          ),
                        ),
                        const SizedBox(height: 18),

                        // 4. Carrera
                        CampoPerfil(
                          etiqueta: 'Carrera',
                          requerido: true,
                          error: _validado ? _errorCarrera : null,
                          child: carrerasAsync.when(
                            loading: () => const _EsqueletoCampo(
                              texto: 'Cargando carreras...',
                            ),
                            error: (_, __) => _ErrorCampoConReintento(
                              onReintentar: () =>
                                  ref.invalidate(carrerasProvider),
                              onOtra: () =>
                                  setState(() => _carrera = Carrera.otra),
                            ),
                            data: (carreras) => CampoCarrera(
                              valor: _carrera,
                              opciones: carreras,
                              onChanged: (c) => setState(() => _carrera = c),
                              hint: 'Elige tu carrera',
                            ),
                          ),
                        ),
                        const SizedBox(height: 18),

                        // 5. Ciudad
                        CampoPerfil(
                          etiqueta: 'Ciudad',
                          requerido: true,
                          error: _validado ? _errorCiudad : null,
                          child: CampoCiudad(
                            controller: _ciudadCtrl,
                          ),
                        ),
                        const SizedBox(height: 18),

                        // 6. Habilidades
                        CampoPerfil(
                          etiqueta: 'Habilidades',
                          requerido: true,
                          error: _validado ? _errorHabilidades : null,
                          child: habilidadesAsync.when(
                            loading: () => const _EsqueletoCampo(
                              texto: 'Cargando habilidades...',
                            ),
                            error: (_, __) => _ErrorCampoConReintento(
                              onReintentar: () =>
                                  ref.invalidate(habilidadesPerfilProvider),
                            ),
                            data: (catalogo) => SelectorHabilidades(
                              catalogo: catalogo,
                              seleccionados: _habilidades,
                              limite: 5,
                              textoContador: '${_habilidades.length} de 5',
                              mensajeLimite:
                                  'Ya elegiste 5. Quita una si quieres '
                                  'cambiarla.',
                              onToggle: _alternarHabilidad,
                            ),
                          ),
                        ),
                        const SizedBox(height: 18),

                        // 7. Disponibilidad
                        CampoPerfil(
                          etiqueta: 'Disponibilidad',
                          requerido: true,
                          ayuda: '¿Cuánto tiempo puedes dedicar a los retos?',
                          error: _validado ? _errorDisponibilidad : null,
                          child: SelectPerfil<Disponibilidad>(
                            valor: _disponibilidad,
                            opciones: Disponibilidad.values,
                            labelOf: (d) => d.etiqueta,
                            onChanged: (d) =>
                                setState(() => _disponibilidad = d),
                            hint: 'Elige tu disponibilidad',
                          ),
                        ),
                        const SizedBox(height: 24),

                        FilledButton(
                          onPressed: (_todoValido && !_guardando && !_listo)
                              ? _guardar
                              : null,
                          style: FilledButton.styleFrom(
                            backgroundColor: AppColors.orange,
                            foregroundColor: AppColors.white,
                            disabledBackgroundColor:
                                AppColors.orange.withValues(alpha: 0.35),
                            minimumSize: const Size.fromHeight(52),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          child: Text(
                            _guardando ? 'Guardando...' : 'Continuar',
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        const SizedBox(height: 10),
                        Center(
                          child: TextButton(
                            onPressed: _guardando ? null : _cerrarSesion,
                            child: const Text(
                              'Cerrar sesión',
                              style: TextStyle(
                                fontSize: 13,
                                color: AppColors.inkMuted,
                                decoration: TextDecoration.underline,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _tarjeta({required Widget child}) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(28),
        boxShadow: const [AppColors.softShadow],
      ),
      padding: const EdgeInsets.all(20),
      child: child,
    );
  }

  void _alternarHabilidad(HabilidadPerfil h) {
    setState(() {
      if (_habilidades.any((x) => x.id == h.id)) {
        _habilidades.removeWhere((x) => x.id == h.id);
      } else if (_habilidades.length < 5) {
        _habilidades.add(h);
      }
    });
  }

  Future<void> _guardar() async {
    setState(() {
      _validado = true;
      _errorServidor = null;
    });
    if (!_todoValido) return;

    setState(() => _guardando = true);
    try {
      await ref.read(perfilRepositoryProvider).guardarOnboarding(
            telefono: _telefonoCtrl.text.trim(),
            fechaNacimiento: _fechaNacimiento!,
            trimestre: _trimestre!,
            carrera: _carrera!.nombre,
            ciudad: _ciudadCtrl.text.trim(),
            habilidadesIds: [for (final h in _habilidades) h.id],
            disponibilidad: _disponibilidad!.codigo,
          );
      if (!mounted) return;
      // El router manda al panel al invalidar el perfil.
      await ref.read(perfilRepositoryProvider).miPerfil();
      ref.invalidate(perfilEstudianteProvider);
      ref.invalidate(studentProfileProvider);
      setState(() => _listo = true);
      await Future<void>.delayed(const Duration(milliseconds: 900));
      if (!mounted) return;
      context.go('/panel');
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorServidor = traducirErrorPerfil(e);
        _guardando = false;
      });
    }
  }

  Future<void> _cerrarSesion() async {
    final confirmar = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: const Text('¿Cerrar sesión?'),
        content: const Text('Tendrás que volver a iniciar sesión.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(d, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(d, true),
            child: const Text('Cerrar sesión'),
          ),
        ],
      ),
    );
    if (confirmar != true || !mounted) return;
    await ref.read(authControllerProvider.notifier).signOut();
    if (!mounted) return;
    context.go('/login');
  }
}

/// Esqueleto con texto mientras carga un catálogo.
class _EsqueletoCampo extends StatelessWidget {
  const _EsqueletoCampo({required this.texto});

  final String texto;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 52,
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(
        color: AppColors.cream,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.line),
      ),
      child: Row(
        children: [
          const SizedBox(
            width: 16,
            height: 16,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              color: AppColors.orange,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              texto,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 14, color: AppColors.inkMuted),
            ),
          ),
        ],
      ),
    );
  }
}

class _ErrorCampoConReintento extends StatelessWidget {
  const _ErrorCampoConReintento({required this.onReintentar, this.onOtra});

  final VoidCallback onReintentar;
  final VoidCallback? onOtra;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.errorBg,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.cloud_off, size: 20, color: AppColors.error),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'No pudimos cargar las opciones.',
                  style: TextStyle(fontSize: 13.5, color: AppColors.error),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              if (onOtra != null)
                TextButton(onPressed: onOtra, child: const Text('Otra')),
              TextButton(
                onPressed: onReintentar,
                child: const Text('Reintentar'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _AvisoError extends StatelessWidget {
  const _AvisoError({required this.mensaje});

  final String mensaje;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.errorBg,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          const Icon(Icons.error_outline, size: 20, color: AppColors.error),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              mensaje,
              style: const TextStyle(
                fontSize: 13.5,
                color: AppColors.error,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
