import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../config/router/rutas.dart';
import '../../../controllers/perfil_estudiante_controller.dart';
import '../../../controllers/providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/perfil_errores.dart';
import '../../../core/utils/perfil_validadores.dart';
import '../../../models/perfil_estudiante.dart';
import '../../../core/perf/perf_log.dart';
import '../../widgets/app_snack.dart';
import '../../widgets/cerrar_sesion.dart';
import '../../perfil/widgets/barra_progreso_perfil.dart';
import '../../perfil/widgets/campo_carrera.dart';
import '../../perfil/widgets/campo_ciudad.dart';
import '../../perfil/widgets/campo_fecha_nacimiento.dart';
import '../../perfil/widgets/campo_perfil.dart';
import '../../perfil/widgets/campo_texto_perfil.dart';
import '../../perfil/widgets/select_perfil.dart';
import '../../perfil/widgets/selector_habilidades.dart';

const String _kUniversidad = 'Universidad Metropolitana';

/// Pestaña "Perfil" del estudiante: "Mi perfil".
///
/// Todo sale de `mi_perfil_estudiante` (via `perfilEstudianteProvider`); no hay
/// datos escritos a mano. Se editan los datos en tres pestañas y se envía a
/// `actualizar_mi_perfil` SOLO lo que cambió.
class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  final _correoCtrl = TextEditingController();
  final _nombreCtrl = TextEditingController();
  final _telefonoCtrl = TextEditingController();
  final _ciudadCtrl = TextEditingController();
  final _bioCtrl = TextEditingController();
  final _linkedinCtrl = TextEditingController();
  final _portafolioCtrl = TextEditingController();

  int _tab = 0;
  PerfilEstudiante? _inicial;
  bool _inicializado = false;
  bool _validado = false;
  bool _guardando = false;
  String? _errorServidor;
  final Set<int> _errores = {};

  Carrera? _carrera;
  int? _trimestre;
  DateTime? _fecha;
  Disponibilidad? _disponibilidad;
  List<HabilidadPerfil> _habilidades = [];

  @override
  void dispose() {
    _correoCtrl.dispose();
    _nombreCtrl.dispose();
    _telefonoCtrl.dispose();
    _ciudadCtrl.dispose();
    _bioCtrl.dispose();
    _linkedinCtrl.dispose();
    _portafolioCtrl.dispose();
    super.dispose();
  }

  void _asegurarInicial(PerfilEstudiante p) {
    if (_inicializado) return;
    _inicializado = true;
    _inicial = p;
    _correoCtrl.text = p.correo;
    _nombreCtrl.text = p.nombre ?? '';
    _telefonoCtrl.text = p.telefono ?? '';
    _ciudadCtrl.text = p.ciudad ?? '';
    _bioCtrl.text = p.bio ?? '';
    // TODO(backend): la función actualizar_mi_perfil aplicada no guarda
    // `linkedin_url` (se quitó a petición del dueño). El campo se conserva para
    // no romper el contrato y poder reactivarlo añadiendo la columna.
    _linkedinCtrl.text = p.linkedinUrl ?? '';
    _portafolioCtrl.text = p.portafolioUrl ?? '';
    final c = p.carrera;
    _carrera = (c == null || c.isEmpty) ? null : Carrera(id: -2, nombre: c);
    _trimestre = p.trimestre;
    _fecha = p.fechaNacimiento;
    _disponibilidad = Disponibilidad.desdeCodigo(p.disponibilidad);
    _habilidades = List<HabilidadPerfil>.from(p.habilidades);
  }

  // ── Validación (se muestra tras el primer intento de guardar) ─────────
  String? get _errorNombre =>
      _validado ? PerfilValidadores.nombre(_nombreCtrl.text) : null;
  String? get _errorTelefono =>
      _validado ? PerfilValidadores.telefono(_telefonoCtrl.text) : null;
  String? get _errorCiudad =>
      _validado ? PerfilValidadores.ciudad(_ciudadCtrl.text) : null;
  String? get _errorCarrera =>
      _validado && _carrera == null ? 'Elige tu carrera.' : null;
  String? get _errorTrimestre =>
      _validado ? PerfilValidadores.trimestre(_trimestre) : null;
  String? get _errorFecha =>
      _validado ? PerfilValidadores.fechaNacimiento(_fecha) : null;
  String? get _errorBio =>
      _validado ? PerfilValidadores.bio(_bioCtrl.text) : null;
  String? get _errorLinkedin => _validado
      ? PerfilValidadores.url(_linkedinCtrl.text, nombreDelCampo: 'LinkedIn')
      : null;
  String? get _errorPortafolio => _validado
      ? PerfilValidadores.url(_portafolioCtrl.text,
          nombreDelCampo: 'portafolio')
      : null;
  String? get _errorHabilidades => _validado && _habilidades.isEmpty
      ? 'Elige al menos una habilidad.'
      : null;
  String? get _errorDisponibilidad => _validado && _disponibilidad == null
      ? 'Elige cuánto tiempo puedes dedicar.'
      : null;

  /// SOLO los campos que cambiaron respecto al perfil cargado.
  Map<String, dynamic> _construirCambios() {
    final p = _inicial;
    if (p == null) return {};
    final cambios = <String, dynamic>{};

    final nombre = _nombreCtrl.text.trim();
    if (!p.verificado && nombre != (p.nombre ?? '').trim()) {
      cambios['nombre'] = nombre;
    }
    final telefono = _telefonoCtrl.text.trim();
    if (telefono != (p.telefono ?? '').trim()) cambios['telefono'] = telefono;
    if (_trimestre != p.trimestre) cambios['trimestre'] = _trimestre;
    final carrera = _carrera?.nombre ?? '';
    if (carrera != (p.carrera ?? '')) cambios['carrera'] = carrera;
    final ciudad = _ciudadCtrl.text.trim();
    if (ciudad != (p.ciudad ?? '').trim()) cambios['ciudad'] = ciudad;
    final disponibilidad = _disponibilidad?.codigo;
    if (disponibilidad != p.disponibilidad) {
      cambios['disponibilidad'] = disponibilidad;
    }
    final bio = _bioCtrl.text.trim();
    if (bio != (p.bio ?? '').trim()) cambios['bio'] = bio;
    final linkedin = _linkedinCtrl.text.trim();
    if (linkedin != (p.linkedinUrl ?? '').trim()) {
      cambios['linkedin_url'] = linkedin;
    }
    final portafolio = _portafolioCtrl.text.trim();
    if (portafolio != (p.portafolioUrl ?? '').trim()) {
      cambios['portafolio_url'] = portafolio;
    }
    if (_fechaDistinto(_fecha, p.fechaNacimiento)) {
      cambios['fecha_nacimiento'] =
          _fecha == null ? '' : PerfilValidadores.fechaIso(_fecha!);
    }
    final ids = _habilidades.map((h) => h.id).toSet();
    final idsIniciales = p.habilidades.map((h) => h.id).toSet();
    if (!_mismosIds(ids, idsIniciales)) {
      cambios['habilidades'] = [for (final h in _habilidades) h.id];
    }
    return cambios;
  }

  static bool _fechaDistinto(DateTime? a, DateTime? b) {
    if (a == null && b == null) return false;
    if (a == null || b == null) return true;
    return a.year != b.year || a.month != b.month || a.day != b.day;
  }

  static bool _mismosIds(Set<int> a, Set<int> b) =>
      a.length == b.length && a.containsAll(b);

  bool get _hayCambios => _construirCambios().isNotEmpty;

  void _cambiar(void Function() fn) {
    setState(() {
      fn();
      _errores.remove(_tab);
      _errorServidor = null;
    });
  }

  int? _tabDelError(Object e) {
    final t = e.toString();
    if (t.contains('TRIMESTRE_INVALIDO') ||
        t.contains('FECHA_INVALIDA') ||
        t.contains('CARRERA_INVALIDA') ||
        t.contains('CIUDAD_INVALIDA') ||
        t.contains('TELEFONO_INVALIDO') ||
        t.contains('NOMBRE_BLOQUEADO') ||
        t.contains('NOMBRE_INVALIDO')) {
      return 0;
    }
    if (t.contains('HABILIDADES_INVALIDAS') ||
        t.contains('DISPONIBILIDAD_INVALIDA')) {
      return 1;
    }
    if (t.contains('BIO_INVALIDA') ||
        t.contains('LINKEDIN_INVALIDO') ||
        t.contains('PORTAFOLIO_INVALIDO')) {
      return 2;
    }
    return null;
  }

  Future<void> _guardar() async {
    final cambios = _construirCambios();
    if (cambios.isEmpty || _guardando) return;
    setState(() {
      _guardando = true;
      _validado = true;
      _errorServidor = null;
    });
    try {
      await ref.read(perfilRepositoryProvider).actualizarPerfil(cambios);
      if (!mounted) return;
      final nuevo = await ref.read(perfilRepositoryProvider).miPerfil();
      if (!mounted) return;
      setState(() {
        _inicial = nuevo;
        _guardando = false;
        _errores.clear();
      });
      ref.invalidate(perfilEstudianteProvider);
      ref.invalidate(studentProfileProvider);
      AppSnack.exito(context, 'Perfil actualizado');
    } catch (e) {
      if (!mounted) return;
      final tab = _tabDelError(e);
      setState(() {
        _errorServidor = traducirErrorPerfilConLimite(e, 10);
        _guardando = false;
        if (tab != null) _errores.add(tab);
      });
    }
  }

  Future<void> _confirmarSalida() async {
    final salir = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: const Text('¿Salir sin guardar?'),
        content: const Text('Tienes cambios sin guardar.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(d, false),
            child: const Text('Seguir editando'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(d, true),
            child: const Text('Salir'),
          ),
        ],
      ),
    );
    if (salir != true || !mounted) return;
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    PerfLog.tick('build.MiPerfil');
    final perfilAsync = ref.watch(perfilEstudianteProvider);
    final perfil = perfilAsync.valueOrNull;
    if (perfilAsync.isLoading && perfil == null) {
      return const Center(
        child: CircularProgressIndicator(color: AppColors.orange),
      );
    }
    if (perfilAsync.hasError && perfil == null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.error_outline_rounded,
                size: 44, color: AppColors.error),
            const SizedBox(height: 12),
            Text(
              'No pudimos cargar tu perfil: ${perfilAsync.error}',
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppColors.inkMuted, fontSize: 14),
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: () => ref.invalidate(perfilEstudianteProvider),
              child: const Text('Reintentar'),
            ),
          ],
        ),
      );
    }
    if (perfil == null) {
      return const Center(
        child: Text('Inicia sesión para visualizar tu perfil.'),
      );
    }
    _asegurarInicial(perfil);

    final miembro = ref.watch(studentProfileProvider).valueOrNull?.createdAt;
    final carrerasAsync = ref.watch(carrerasProvider);
    final habilidadesAsync = ref.watch(habilidadesPerfilProvider);

    return PopScope(
      canPop: !_hayCambios,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _confirmarSalida();
      },
      child: Column(
        children: [
          Expanded(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 720),
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 24, 20, 24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      LayoutBuilder(builder: (context, c) {
                        const titulo = Text(
                          'Mi perfil',
                          style: TextStyle(
                            fontSize: 26,
                            fontWeight: FontWeight.w800,
                            color: AppColors.navy900,
                          ),
                        );
                        final pildora = perfil.carnetRegistrado
                            ? _pillCarnetRegistrado()
                            : null;
                        if (pildora == null) return titulo;
                        if (c.maxWidth >= 380) {
                          return Row(
                            children: [
                              const Expanded(child: titulo),
                              const SizedBox(width: 8),
                              pildora,
                            ],
                          );
                        }
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            titulo,
                            const SizedBox(height: 8),
                            Align(
                              alignment: Alignment.centerRight,
                              child: pildora,
                            ),
                          ],
                        );
                      }),
                      const SizedBox(height: 16),
                      BarraProgresoPerfil(valor: perfil.progreso),
                      const SizedBox(height: 6),
                      Text(
                        _textoTeFalta(perfil),
                        style: const TextStyle(
                          fontSize: 13,
                          color: AppColors.inkMuted,
                        ),
                      ),
                      if (_errorServidor != null) ...[
                        const SizedBox(height: 12),
                        _AvisoError(mensaje: _errorServidor!),
                      ],
                      const SizedBox(height: 16),
                      _tarjeta(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            CampoPerfil(
                              etiqueta: 'Correo',
                              child: CampoTextoPerfil(
                                controller: _correoCtrl,
                                readOnly: true,
                              ),
                            ),
                            const SizedBox(height: 16),
                            _pestanas(),
                            const SizedBox(height: 20),
                            switch (_tab) {
                              0 => _tabLoBasico(carrerasAsync),
                              1 => _tabHabilidades(habilidadesAsync),
                              _ => _tabSobreTi(perfil),
                            },
                            if (miembro != null) ...[
                              const SizedBox(height: 20),
                              Text(
                                'Miembro desde '
                                '${PerfilValidadores.fechaDDMMAAAA(miembro)}',
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: AppColors.inkMuted,
                                ),
                              ),
                            ],
                            const SizedBox(height: 20),
                            Center(
                              child: TextButton.icon(
                                onPressed: () => cerrarSesion(context, ref),
                                icon:
                                    const Icon(Icons.logout_rounded, size: 18),
                                label: const Text('Cerrar sesión'),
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
          _footerGuardar(),
        ],
      ),
    );
  }

  String _textoTeFalta(PerfilEstudiante p) {
    final faltan = p.datosPendientes;
    if (faltan.isEmpty) return '¡Tu perfil está completo!';
    return 'Te falta: ${_unir(faltan)}.';
  }

  static String _unir(List<String> l) {
    if (l.length == 1) return l.first;
    return '${l.sublist(0, l.length - 1).join(', ')} y ${l.last}';
  }

  Widget _pillCarnetRegistrado() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: AppColors.successBg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: const Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.check_circle, size: 16, color: AppColors.success),
          SizedBox(width: 6),
          Text(
            'Carnet registrado',
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: AppColors.success,
            ),
          ),
        ],
      ),
    );
  }

  Widget _tarjeta({required Widget child}) {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(28),
        boxShadow: const [AppColors.softShadow],
      ),
      padding: const EdgeInsets.all(20),
      child: child,
    );
  }

  Widget _pestanas() {
    const etiquetas = [
      '1. Lo básico',
      '2. Habilidades y tiempo',
      '3. Sobre ti',
    ];
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      alignment: WrapAlignment.center,
      children: [
        for (var i = 0; i < etiquetas.length; i++) _pildora(etiquetas[i], i),
      ],
    );
  }

  Widget _pildora(String texto, int indice) {
    final activa = _tab == indice;
    final conError = _errores.contains(indice);
    return Semantics(
      button: true,
      selected: activa,
      label: texto,
      child: InkWell(
        onTap: () => setState(() => _tab = indice),
        borderRadius: BorderRadius.circular(999),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: activa ? AppColors.navy900 : AppColors.yellowSoft,
            borderRadius: BorderRadius.circular(999),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: Text(
                  texto,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: activa ? AppColors.white : AppColors.navy900,
                  ),
                ),
              ),
              if (conError) ...[
                const SizedBox(width: 4),
                Container(
                  width: 8,
                  height: 8,
                  decoration: const BoxDecoration(
                    color: AppColors.error,
                    shape: BoxShape.circle,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _tabLoBasico(AsyncValue<List<Carrera>> carrerasAsync) {
    final p = _inicial!;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        CampoPerfil(
          etiqueta: 'Nombre completo',
          ayuda: p.verificado ? 'Viene de tu carnet.' : null,
          error: _errorNombre,
          child: CampoTextoPerfil(
            controller: _nombreCtrl,
            readOnly: p.verificado,
            hint: 'Tu nombre completo',
            error: _errorNombre,
            onChanged: (_) => _cambiar(() {}),
          ),
        ),
        const SizedBox(height: 16),
        const Text(
          'Universidad',
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w700,
            color: AppColors.navy900,
          ),
        ),
        const SizedBox(height: 6),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          decoration: BoxDecoration(
            color: AppColors.cream,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.line),
          ),
          child: const Text(
            _kUniversidad,
            style: TextStyle(fontSize: 15, color: AppColors.navy900),
          ),
        ),
        const SizedBox(height: 16),
        CampoPerfil(
          etiqueta: 'Carrera',
          error: _errorCarrera,
          child: carrerasAsync.when(
            loading: () => const _EsqueletoCampo(
              texto: 'Cargando carreras...',
            ),
            error: (_, __) => _ErrorCarga(
              onReintentar: () => ref.invalidate(carrerasProvider),
              onOtra: () => _cambiar(() => _carrera = Carrera.otra),
            ),
            data: (carreras) => CampoCarrera(
              valor: _carrera,
              opciones: carreras,
              onChanged: (c) => _cambiar(() => _carrera = c),
            ),
          ),
        ),
        const SizedBox(height: 16),
        CampoPerfil(
          etiqueta: 'Trimestre',
          error: _errorTrimestre,
          child: SelectPerfil<int>(
            valor: _trimestre,
            opciones: [for (var i = 1; i <= 14; i++) i],
            labelOf: (v) => 'Trimestre $v',
            onChanged: (v) => _cambiar(() => _trimestre = v),
            hint: 'Elige tu trimestre',
          ),
        ),
        const SizedBox(height: 16),
        CampoPerfil(
          etiqueta: 'Ciudad',
          error: _errorCiudad,
          child: CampoCiudad(
            controller: _ciudadCtrl,
            error: _errorCiudad,
          ),
        ),
        const SizedBox(height: 16),
        CampoPerfil(
          etiqueta: 'Teléfono',
          ayuda: 'Ej.: 0412 1234567',
          error: _errorTelefono,
          child: CampoTextoPerfil(
            controller: _telefonoCtrl,
            keyboardType: TextInputType.phone,
            inputFormatters: [
              FilteringTextInputFormatter.allow(RegExp(r'[0-9 +\-()]')),
            ],
            error: _errorTelefono,
            onChanged: (_) => _cambiar(() {}),
          ),
        ),
        const SizedBox(height: 16),
        CampoPerfil(
          etiqueta: 'Fecha de nacimiento',
          ayuda: 'Debes tener entre 16 y 27 años.',
          error: _errorFecha,
          child: CampoFechaNacimiento(
            valor: _fecha,
            onChanged: (f) => _cambiar(() => _fecha = f),
          ),
        ),
      ],
    );
  }

  Widget _tabHabilidades(AsyncValue<List<HabilidadPerfil>> habilidadesAsync) {
    return habilidadesAsync.when(
      loading: () => const _EsqueletoCampo(texto: 'Cargando habilidades...'),
      error: (_, __) => _ErrorCarga(
        onReintentar: () => ref.invalidate(habilidadesPerfilProvider),
      ),
      data: (catalogo) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CampoPerfil(
            etiqueta: 'Habilidades',
            ayuda: 'Elige hasta 10.',
            error: _errorHabilidades,
            child: SelectorHabilidades(
              catalogo: catalogo,
              seleccionados: _habilidades,
              limite: 10,
              textoContador: '${_habilidades.length} de 10',
              mensajeLimite: 'Ya elegiste 10. Quita una si quieres cambiarla.',
              onToggle: _alternarHabilidad,
            ),
          ),
          const SizedBox(height: 16),
          CampoPerfil(
            etiqueta: 'Disponibilidad',
            ayuda: '¿Cuánto tiempo puedes dedicar a los retos?',
            error: _errorDisponibilidad,
            child: SelectPerfil<Disponibilidad>(
              valor: _disponibilidad,
              opciones: Disponibilidad.values,
              labelOf: (d) => d.etiqueta,
              onChanged: (d) => _cambiar(() => _disponibilidad = d),
              hint: 'Elige tu disponibilidad',
            ),
          ),
        ],
      ),
    );
  }

  void _alternarHabilidad(HabilidadPerfil h) {
    _cambiar(() {
      if (_habilidades.any((x) => x.id == h.id)) {
        _habilidades.removeWhere((x) => x.id == h.id);
      } else if (_habilidades.length < 10) {
        _habilidades.add(h);
      }
    });
  }

  Widget _tabSobreTi(PerfilEstudiante p) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        CampoPerfil(
          etiqueta: 'Descripción corta',
          ayuda: 'Hasta 300 caracteres.',
          error: _errorBio,
          child: CampoTextoPerfil(
            controller: _bioCtrl,
            maxLines: 4,
            maxLength: 300,
            hint: 'Cuéntanos algo sobre ti',
            error: _errorBio,
            onChanged: (_) => _cambiar(() {}),
          ),
        ),
        const SizedBox(height: 16),
        CampoPerfil(
          etiqueta: 'LinkedIn',
          ayuda: 'Opcional. Debe empezar con https://',
          error: _errorLinkedin,
          child: CampoTextoPerfil(
            controller: _linkedinCtrl,
            keyboardType: TextInputType.url,
            hint: 'https://linkedin.com/in/...',
            error: _errorLinkedin,
            onChanged: (_) => _cambiar(() {}),
          ),
        ),
        const SizedBox(height: 16),
        CampoPerfil(
          etiqueta: 'Portafolio',
          ayuda: 'Opcional. Debe empezar con https://',
          error: _errorPortafolio,
          child: CampoTextoPerfil(
            controller: _portafolioCtrl,
            keyboardType: TextInputType.url,
            hint: 'https://...',
            error: _errorPortafolio,
            onChanged: (_) => _cambiar(() {}),
          ),
        ),
        const SizedBox(height: 20),
        _tarjetaCarnet(p),
        if (!p.carnetRegistrado && !p.verificado) ...[
          const SizedBox(height: 16),
          OutlinedButton.icon(
            onPressed: () => context.push(AppRoutes.scanner),
            icon: const Icon(Icons.qr_code_scanner_rounded, size: 20),
            label: const Text('Escanear mi carnet'),
          ),
        ],
      ],
    );
  }

  Widget _tarjetaCarnet(PerfilEstudiante p) {
    final registrado = p.carnetRegistrado;
    final color = registrado ? AppColors.success : AppColors.inkMuted;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.cream,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.line),
      ),
      child: Row(
        children: [
          Icon(
            registrado ? Icons.badge_rounded : Icons.help_outline_rounded,
            size: 28,
            color: color,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Tu carnet',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: AppColors.navy900,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  registrado ? 'Carnet registrado' : 'Aún no registrado',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: color,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _footerGuardar() {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 720),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
          decoration: const BoxDecoration(
            color: AppColors.white,
            border: Border(top: BorderSide(color: AppColors.line)),
          ),
          child: FilledButton(
            onPressed: (_hayCambios && !_guardando) ? _guardar : null,
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.orange,
              foregroundColor: AppColors.white,
              disabledBackgroundColor: AppColors.orange.withValues(alpha: 0.35),
              minimumSize: const Size.fromHeight(52),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            child: Text(
              _guardando ? 'Guardando...' : 'Guardar cambios',
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ),
      ),
    );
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

class _ErrorCarga extends StatelessWidget {
  const _ErrorCarga({required this.onReintentar, this.onOtra});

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
