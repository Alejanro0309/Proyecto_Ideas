import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../controllers/providers.dart';
import '../../../controllers/reto_form_controller.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/breakpoints.dart';
import '../../../core/utils/preguntas_validador.dart';
import '../../../models/pregunta_reto.dart';
import '../../../models/reto.dart';
import '../../../models/reto_empresa.dart';
import '../../../utils/fecha_es.dart';
import '../../../utils/construir_cambios_reto.dart';
import 'empresa_refresco.dart';
import 'widgets/pregunta_reto_card.dart';
import 'widgets/preguntas_sugeridas_sheet.dart';
import '../widgets/rumbo_card.dart';
import '../widgets/app_snack.dart';
import '../../core/utils/comision.dart';

/// Crear o editar un reto: `/empresa/retos/nuevo` y `/empresa/retos/:id/editar`.
class EmpresaFormScreen extends ConsumerStatefulWidget {
  const EmpresaFormScreen({super.key, this.retoId});

  /// null = crear.
  final String? retoId;

  @override
  ConsumerState<EmpresaFormScreen> createState() => _EmpresaFormScreenState();
}

class _EmpresaFormScreenState extends ConsumerState<EmpresaFormScreen> {
  final _formKey = GlobalKey<FormState>();

  final _tituloCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  final _pagoCtrl = TextEditingController();

  String? _areaSlug;
  List<String> _habilidades = [];
  List<String> _entregables = [''];
  int _duracion = 3;
  int _cupos = 1;
  DateTime _fechaLimite = DateTime.now().add(const Duration(days: 14));

  /// Campo al que corresponde el ÚLTIMO error del servidor
  /// ('cupos', 'fecha' o 'entregables'): el mensaje se muestra junto a él en
  /// rojo, no solo como aviso suelto.
  String? _campoConError;

  List<PreguntaReto> _preguntas = [];
  bool _modoBloqueado = false;
  bool _cargado = false;

  /// Estado del reto cargado (`borrador`, `publicado`, `cerrado`...).
  String _retoEstado = 'borrador';
  bool _mostrarErroresPreguntas = false;
  int _versionPreguntas = 0;

  /// Foto de los valores al cargar (o al guardar), para detectar cambios.
  Map<String, dynamic> _original = const {};

  /// Reto cargado del servidor: es la referencia para saber qué cambió y qué
  /// está bloqueado.
  RetoEditable? _originalReto;

  @override
  void dispose() {
    _tituloCtrl.dispose();
    _descCtrl.dispose();
    _pagoCtrl.dispose();
    super.dispose();
  }

  Future<void> _cargar() async {
    if (widget.retoId == null) return;
    final reto = await ref
        .read(retoFormControllerProvider(widget.retoId).notifier)
        .cargar();
    if (reto == null || !mounted) return;
    setState(() {
      _originalReto = reto;
      _tituloCtrl.text = reto.titulo;
      _descCtrl.text = reto.descripcion;
      _pagoCtrl.text = '${reto.presupuestoUsd}';
      _areaSlug = reto.areaSlug;
      _habilidades = reto.habilidades;
      _entregables = reto.entregables.isEmpty ? [''] : reto.entregables;
      _duracion = reto.duracionDias;
      _cupos = reto.cupos;
      _fechaLimite = reto.fechaLimite;
      _preguntas = reto.preguntas;
      _modoBloqueado = reto.bloqueado;
      _retoEstado = reto.estado;
      _cargado = true;
      _versionPreguntas++;
      _original = _snapshot();
    });
  }

  /// Foto de los valores del formulario, para saber si hay cambios sin
  /// guardar. Se compara en JSON con `_original`.
  Map<String, dynamic> _snapshot() => <String, dynamic>{
        'titulo': _tituloCtrl.text,
        'descripcion': _descCtrl.text,
        'pago': _pagoCtrl.text,
        'area': _areaSlug,
        'habilidades': List<String>.from(_habilidades),
        'entregables': List<String>.from(_entregables),
        'duracion': _duracion,
        'cupos': _cupos,
        'fecha': _fechaLimite.toIso8601String(),
        'preguntas': [
          for (final p in _preguntas)
            <String, dynamic>{
              'tipo': p.tipo.codigo,
              'enunciado': p.enunciado,
              'opciones': List<String>.from(p.opciones),
              'correcta': p.correcta,
            },
        ],
      };

  /// ¿Hay cambios sin guardar? Se compara la foto en JSON (así las listas y
  /// los mapas anidados se comparan de verdad, cosa que `mapEquals` no hace).
  bool get _sucio => jsonEncode(_snapshot()) != jsonEncode(_original);

  /// "Volver a mis retos": si hay cambios sin guardar, pide confirmación.
  Future<void> _salir() async {
    if (!_sucio) {
      if (mounted) context.go('/empresa/retos');
      return;
    }
    final salir = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('¿Salir sin guardar?'),
        content: const Text('Se perderán los cambios que no guardaste.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Seguir editando'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Salir'),
          ),
        ],
      ),
    );
    if (salir == true && mounted) context.go('/empresa/retos');
  }

  @override
  void initState() {
    super.initState();
    _preguntas = _preguntasVacias();
    _original = _snapshot();
    // Que el formulario se reconstruya al escribir: si no, el botón
    // "Guardar cambios" no sabe que hay cambios y queda deshabilitado.
    _tituloCtrl.addListener(_alCambiarCtrl);
    _descCtrl.addListener(_alCambiarCtrl);
    _pagoCtrl.addListener(_alCambiarCtrl);
    // Cargar en initState modificaba el provider DURANTE el build y Riverpod
    // lo rechazaba: el formulario de edición se quedaba con los valores por
    // defecto (vacíos). Se carga después del primer frame.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _cargar();
    });
  }

  void _alCambiarCtrl() {
    if (mounted) setState(() {});
  }

  static List<PreguntaReto> _preguntasVacias() => const [
        PreguntaReto(
            orden: 1, tipo: TipoPregunta.seleccionSimple, enunciado: ''),
        PreguntaReto(
            orden: 2, tipo: TipoPregunta.seleccionSimple, enunciado: ''),
        PreguntaReto(orden: 3, tipo: TipoPregunta.desarrollo, enunciado: ''),
      ];

  static const List<Map<String, dynamic>> _recomendadasFijas = [
    {
      'tipo': TipoPregunta.seleccionSimple,
      'enunciado':
          '¿Cuánta experiencia tienes con las herramientas de este reto?',
      'opciones': [
        'Ninguna, quiero aprender',
        'Básica',
        'Intermedia',
        'Avanzada'
      ],
    },
    {
      'tipo': TipoPregunta.seleccionSimple,
      'enunciado': '¿Cuántas horas por día puedes dedicarle?',
      'opciones': [
        'Menos de 1 hora',
        '1 a 2 horas',
        '3 a 4 horas',
        'Más de 4 horas'
      ],
    },
    {
      'tipo': TipoPregunta.desarrollo,
      'enunciado': 'En pocas palabras, ¿cómo abordarías este reto?',
    },
  ];

  /// Las 3 recomendadas. Si el banco ya cargó, usa sus textos y tipos; si no,
  /// se queda con la lista local.
  List<PreguntaReto> _las3Recomendadas() {
    final banco = ref.read(preguntasSugeridasProvider).valueOrNull ?? const [];
    final porEnunciado = {
      for (final s in banco) s.enunciado.trim(): s,
    };
    return [
      for (var i = 0; i < _recomendadasFijas.length; i++)
        porEnunciado[_recomendadasFijas[i]['enunciado'] as String]
                ?.comoPregunta(i + 1) ??
            PreguntaReto(
              orden: i + 1,
              tipo: _recomendadasFijas[i]['tipo'] as TipoPregunta,
              enunciado: _recomendadasFijas[i]['enunciado'] as String,
              opciones: List<String>.from(
                  _recomendadasFijas[i]['opciones'] as List? ?? const []),
            ),
    ];
  }

  Future<void> _usarLas3Recomendadas() async {
    final hayContenido = _preguntas.any((p) =>
        p.enunciado.trim().isNotEmpty ||
        p.opciones.any((o) => o.trim().isNotEmpty));
    if (hayContenido && !_modoBloqueado) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Usar las 3 recomendadas'),
          content:
              const Text('Se reemplazará el contenido actual. ¿Continuar?'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Continuar'),
            ),
          ],
        ),
      );
      if (ok != true) return;
    }
    setState(() {
      _preguntas = _las3Recomendadas();
      _mostrarErroresPreguntas = false;
      _versionPreguntas++;
    });
  }

  String _areaNombre() {
    final areas = ref.read(areasProvider).valueOrNull ?? const <Area>[];
    for (final a in areas) {
      if (a.slug == _areaSlug) return a.nombre;
    }
    return _areaSlug ?? 'General';
  }

  Set<String> _enunciadosUsados({int? excepto}) => {
        for (var i = 0; i < _preguntas.length; i++)
          if (i != excepto) _preguntas[i].enunciado.trim(),
      }..removeWhere((s) => s.isEmpty);

  Future<void> _elegirSugerida(int i) async {
    final elegida = await mostrarPreguntasSugeridas(
      context,
      areaSlug: _areaSlug,
      areaNombre: _areaNombre(),
      enunciadosUsados: _enunciadosUsados(excepto: i),
    );
    if (elegida == null || !mounted) return;
    final actual = _preguntas[i];
    final tieneContenido = actual.enunciado.trim().isNotEmpty ||
        actual.opciones.any((o) => o.trim().isNotEmpty);
    if (tieneContenido && !_modoBloqueado) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Elegir de las sugeridas'),
          content: const Text(
              'Se reemplazará el contenido de esta pregunta. ¿Continuar?'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Continuar'),
            ),
          ],
        ),
      );
      if (ok != true) return;
    }
    setState(() {
      _preguntas[i] = elegida.comoPregunta(actual.orden);
      _mostrarErroresPreguntas = false;
      _versionPreguntas++;
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(retoFormControllerProvider(widget.retoId));
    final areasAsync = ref.watch(areasProvider);

    final editando = widget.retoId != null;
    final bloqueos = _bloqueosDe(state);
    // Cerrado o completado: no se ofrece nada editable.
    final cerradoOCompletado = bloqueos.cerrado;
    // Si el servidor no respondió, se deduce del estado del reto.
    final camposBasicosBloqueados = bloqueos.camposBasicos;
    final habilidadesBloqueadas = bloqueos.habilidades;
    final entregablesBloqueados = bloqueos.entregables;
    final preguntasBloqueadas = bloqueos.preguntas;
    final seleccionados = bloqueos.seleccionados;
    final postulaciones = bloqueos.postulaciones;

    if (editando && cerradoOCompletado && _cargado) {
      return Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: RumboCard(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const AppBanner.error(
                    'Este reto está cerrado y no se puede editar.',
                  ),
                  const SizedBox(height: 16),
                  Wrap(
                    children: [
                      OutlinedButton(
                        onPressed: () => context.go('/empresa/retos'),
                        child: const Text('Volver a mis retos'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    // En edición NO se dibuja el formulario hasta tener los datos: un
    // formulario vacío con "Guardar cambios" habilitado podía borrar la
    // descripción del reto. Mientras carga se ve un esqueleto; si falla, el
    // error con "Reintentar".
    if (editando && !_cargado) {
      if (state.isLoading) return const _EsqueletoFormulario();
      if (state.errorMessage != null) {
        return Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: RumboCard(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    AppBanner.error(state.errorMessage!),
                    const SizedBox(height: 16),
                    Wrap(
                      children: [
                        FilledButton(
                          onPressed: _cargar,
                          child: const Text('Reintentar'),
                        ),
                        const SizedBox(width: 12),
                        OutlinedButton(
                          onPressed: () => context.go('/empresa/retos'),
                          child: const Text('Volver a mis retos'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      }
    }

    // La pantalla vive en `/empresa/retos/nuevo` y `/:id/editar`, que son
    // rutas HIJAS del shell, así que el Scaffold y la barra los da el shell.
    return Form(
      key: _formKey,
      child: SingleChildScrollView(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1120),
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: TextButton.icon(
                          onPressed: _salir,
                          icon: const Icon(Icons.arrow_back_rounded, size: 18),
                          label: const Text('Volver a mis retos'),
                          style: TextButton.styleFrom(
                            foregroundColor: AppColors.inkMuted,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    widget.retoId == null ? 'Crear reto' : 'Editar reto',
                    style: const TextStyle(
                      fontSize: 32,
                      fontWeight: FontWeight.w800,
                      color: AppColors.navy900,
                    ),
                  ),
                  const SizedBox(height: 24),
                  if (state.errorMessage != null) ...[
                    AppBanner.error(state.errorMessage!),
                    const SizedBox(height: 16),
                  ],
                  if (editando) ...[
                    const AppBanner.info(
                      'Si cambias la descripción, los estudiantes verán el '
                      'texto nuevo.',
                    ),
                    const SizedBox(height: 16),
                  ],
                  if (camposBasicosBloqueados) ...[
                    const AppBanner.aviso(
                      'Para corregir el título o el pago, elimina este reto '
                      '(si nadie fue seleccionado) y crea uno nuevo.',
                    ),
                    const SizedBox(height: 16),
                  ],
                  if (_modoBloqueado || seleccionados > 0) ...[
                    const AppBanner.aviso(
                      'Este reto ya tiene estudiantes seleccionados. Solo '
                      'puedes editar la descripción, la fecha límite y los '
                      'cupos.',
                    ),
                    const SizedBox(height: 16),
                  ],
                  _seccionDatos(
                    areasAsync,
                    bloqueados: camposBasicosBloqueados,
                    habilidadesBloqueadas: habilidadesBloqueadas,
                    seleccionados: seleccionados,
                  ),
                  const SizedBox(height: 24),
                  _seccionEntregables(bloqueado: entregablesBloqueados),
                  const SizedBox(height: 24),
                  _seccionPreguntas(
                    bloqueado: preguntasBloqueadas,
                    porPostulaciones: postulaciones > 0 && seleccionados == 0,
                  ),
                  const SizedBox(height: 24),
                  // Barra de acciones (antes era bottomNavigationBar). En el
                  // teléfono se apilan: dos botones de ancho completo son más
                  // fáciles de alcanzar con el pulgar y ninguna etiqueta se
                  // corta.
                  () {
                    final borrador = OutlinedButton(
                      onPressed: (state.isSaving ||
                              (editando && !_cargado) ||
                              !_cambiosActuales(publicar: false).isNotEmpty)
                          ? null
                          : () => _guardar(publicar: false),
                      child: const Text('Guardar borrador'),
                    );
                    final publicar = FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.orange,
                        foregroundColor: Colors.white,
                        minimumSize: const Size.fromHeight(48),
                      ),
                      onPressed: (state.isSaving ||
                              (editando && !_cargado) ||
                              !_cambiosActuales(publicar: true).isNotEmpty)
                          ? null
                          : () => _guardar(publicar: true),
                      child: Text(
                        widget.retoId == null ? 'Publicar' : 'Guardar cambios',
                      ),
                    );
                    if (Breakpoints.deAncho(MediaQuery.sizeOf(context).width) ==
                        TipoPantalla.compacto) {
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          borrador,
                          const SizedBox(height: 12),
                          publicar,
                        ],
                      );
                    }
                    return Row(
                      children: [
                        Expanded(child: borrador),
                        const SizedBox(width: 12),
                        Expanded(child: publicar),
                      ],
                    );
                  }(),
                  const SizedBox(height: 32),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _seccionDatos(
    AsyncValue<List<Area>> areasAsync, {
    required bool bloqueados,
    required bool habilidadesBloqueadas,
    required int seleccionados,
  }) {
    return RumboCard(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Datos del reto',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: AppColors.navy900,
            ),
          ),
          const SizedBox(height: 16),
          TextFormField(
            key: const Key('campo-titulo'),
            controller: _tituloCtrl,
            enabled: !bloqueados,
            maxLength: 120,
            decoration: InputDecoration(
              labelText: 'Título',
              helperText: bloqueados
                  ? 'No se puede cambiar después de publicar'
                  : 'Entre 5 y 120 caracteres',
              suffixIcon: bloqueados ? _candado() : null,
            ),
            // Bloqueado: no se valida nunca ni muestra errores.
            validator: bloqueados
                ? null
                : (v) {
                    final t = (v ?? '').trim();
                    if (t.length < 5 || t.length > 120) {
                      return 'El título debe tener entre 5 y 120 caracteres.';
                    }
                    return null;
                  },
          ),
          const SizedBox(height: 16),
          areasAsync.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (_, __) => const Text('No pudimos cargar las áreas.'),
            data: (areas) => DropdownButtonFormField<String>(
              value: _areaSlug,
              isExpanded: true,
              items: [
                for (final a in areas)
                  DropdownMenuItem(
                    value: a.slug,
                    child: Text(
                      a.nombre,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
              ],
              onChanged: bloqueados ? null : (v) => setState(() => _areaSlug = v),
              decoration: InputDecoration(
                labelText: 'Área',
                helperText: bloqueados
                    ? 'No se puede cambiar después de publicar'
                    : null,
                suffixIcon: bloqueados ? _candado() : null,
              ),
              validator: bloqueados
                  ? null
                  : (v) => v == null ? 'Elige un área.' : null,
            ),
          ),
          const SizedBox(height: 16),
          _HabilidadesForm(
            enabled: !habilidadesBloqueadas,
            seleccionadas: _habilidades,
            onChanged: (h) => setState(() => _habilidades = h),
          ),
          if (habilidadesBloqueadas) ...[
            const SizedBox(height: 8),
            const Text(
              'No se puede cambiar después de publicar',
              style: TextStyle(fontSize: 12, color: AppColors.inkMuted),
            ),
          ],
          const SizedBox(height: 16),
          TextFormField(
            key: const Key('campo-descripcion'),
            controller: _descCtrl,
            enabled: true,
            maxLines: 5,
            maxLength: 2000,
            decoration: const InputDecoration(
              labelText: 'Descripción',
              alignLabelWithHint: true,
            ),
          ),
          const SizedBox(height: 16),
          () {
            final duracion = DropdownButtonFormField<int>(
              value: _duracion,
              isExpanded: true,
              items: [
                for (var d = 1; d <= 7; d++)
                  DropdownMenuItem(
                      value: d, child: Text(d == 1 ? '1 día' : '$d días')),
              ],
              onChanged: bloqueados
                  ? null
                  : (v) => setState(() => _duracion = v ?? 3),
              decoration: InputDecoration(
                labelText: 'Duración',
                helperText: bloqueados
                    ? 'No se puede cambiar después de publicar'
                    : 'Días que tendrá el estudiante para entregar',
                suffixIcon: bloqueados ? _candado() : null,
              ),
            );
            final presupuesto = Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextFormField(
                  controller: _pagoCtrl,
                  enabled: !bloqueados,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                    labelText: 'Presupuesto',
                    prefixText: 'US\$ ',
                    helperText: bloqueados
                        ? 'No se puede cambiar después de publicar'
                        : 'Lo que paga la empresa',
                    suffixIcon: bloqueados ? _candado() : null,
                  ),
                  onChanged: bloqueados ? null : (_) => setState(() {}),
                  validator: bloqueados
                      ? null
                      : (v) {
                          final n = int.tryParse(v ?? '');
                          if (n == null || n < 1) {
                            return 'Escribe un pago válido en USD.';
                          }
                          return null;
                        },
                ),
                if (_desglosePago().isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      _desglosePago(),
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.inkMuted,
                      ),
                    ),
                  ),
              ],
            );
            // En el teléfono van apilados: juntos no caben y el dropdown se
            // aplasta (desbordaba 38 px en 360).
            if (Breakpoints.deAncho(MediaQuery.sizeOf(context).width) ==
                TipoPantalla.compacto) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  duracion,
                  const SizedBox(height: 16),
                  presupuesto,
                ],
              );
            }
            return Row(
              children: [
                Expanded(child: duracion),
                const SizedBox(width: 12),
                Expanded(child: presupuesto),
              ],
            );
          }(),
          const SizedBox(height: 16),
          InkWell(
            onTap: _modoBloqueado ? null : _elegirFecha,
            child: InputDecorator(
              decoration: const InputDecoration(
                labelText: 'Postulaciones hasta',
                helperText: 'Hasta cuándo se pueden postular estudiantes',
              ),
              child: Text(FechaEs.formatoCorto(_fechaLimite)),
            ),
          ),
          if (_campoConError == 'fecha')
            _errorDeCampo('La fecha límite no puede ser anterior a hoy.'),
          const SizedBox(height: 16),
          Row(
            children: [
              // Flexible: con el texto al 200 % la etiqueta cede en vez de
              // desbordar la fila.
              const Flexible(
                child: Text(
                  'Cupos',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const Spacer(),
              IconButton(
                onPressed: _modoBloqueado || _cupos <= 1
                    ? null
                    : () => setState(() => _cupos--),
                icon: const Icon(Icons.remove_circle_outline),
              ),
              Text('$_cupos'),
              IconButton(
                onPressed: _modoBloqueado || _cupos >= 10
                    ? null
                    : () => setState(() => _cupos++),
                icon: const Icon(Icons.add_circle_outline),
              ),
            ],
          ),
          // El error de cupos se muestra JUNTO al campo, no como barra suelta.
          if ((seleccionados > 0 && _cupos < seleccionados) ||
              _campoConError == 'cupos')
            _errorDeCampo('Los cupos no pueden ser menos que los estudiantes '
                'seleccionados.'),
        ],
      ),
    );
  }

  Widget _seccionEntregables({required bool bloqueado}) {
    return RumboCard(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Entregables',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: AppColors.navy900,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            bloqueado
                ? 'No se puede cambiar después de publicar'
                : 'Escribe lo que debe entregar el estudiante. Lo marcará como '
                    'una lista de pendientes.',
            style: const TextStyle(fontSize: 13, color: AppColors.inkMuted),
          ),
          if (bloqueado) ...[
            const SizedBox(height: 8),
            _avisoCandado('No se puede cambiar después de publicar'),
          ],
          const SizedBox(height: 16),
          for (var i = 0; i < _entregables.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      initialValue: _entregables[i],
                      enabled: !bloqueado,
                      maxLength: 140,
                      onChanged: (v) => _entregables[i] = v,
                      decoration: InputDecoration(
                        labelText: 'Entregable ${i + 1}',
                        suffixIcon: _entregables.length > 1
                            ? IconButton(
                                icon: const Icon(Icons.close, size: 18),
                                onPressed: bloqueado
                                    ? null
                                    : () => setState(
                                        () => _entregables.removeAt(i)),
                              )
                            : (bloqueado ? _candado() : null),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          Text('${_entregables.length} de 8'),
          if (_campoConError == 'entregables')
            _errorDeCampo(
              'Agrega de 1 a 8 entregables (máx. 140 caracteres).',
            ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: bloqueado || _entregables.length >= 8
                ? null
                : () => setState(() => _entregables.add('')),
            icon: const Icon(Icons.add),
            label: const Text('Agregar entregable'),
          ),
        ],
      ),
    );
  }

  Widget _seccionPreguntas({
    required bool bloqueado,
    required bool porPostulaciones,
  }) {
    return RumboCard(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Tres preguntas para el candidato',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: AppColors.navy900,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            bloqueado
                ? (porPostulaciones
                    ? 'Ya hay postulaciones: las preguntas no se pueden '
                        'cambiar.'
                    : 'Ya hay estudiantes seleccionados: las preguntas no se '
                        'pueden cambiar.')
                : 'Estas preguntas te ayudan a decidir quién es la persona '
                    'indicada. Los estudiantes las responden al postularse.',
            style: const TextStyle(fontSize: 13, color: AppColors.inkMuted),
          ),
          if (bloqueado) ...[
            const SizedBox(height: 8),
            _avisoCandado(
              porPostulaciones
                  ? 'Ya hay postulaciones: las preguntas no se pueden cambiar.'
                  : 'Ya hay estudiantes seleccionados: las preguntas no se '
                      'pueden cambiar.',
            ),
          ],
          const SizedBox(height: 16),
          OutlinedButton(
            onPressed: bloqueado ? null : _usarLas3Recomendadas,
            child: const Text('Usar las 3 recomendadas'),
          ),
          const SizedBox(height: 16),
          for (var i = 0; i < _preguntas.length; i++)
            PreguntaRetoCard(
              key: ValueKey('pregunta-$i-$_versionPreguntas'),
              pregunta: _preguntas[i],
              bloqueado: bloqueado,
              mostrarError: _mostrarErroresPreguntas,
              onChanged: (p) => setState(() => _preguntas[i] = p),
              onElegirSugerida: () => _elegirSugerida(i),
            ),
          const SizedBox(height: 8),
          _vistaPreviaPreguntas(),
        ],
      ),
    );
  }

  /// Candado + texto de solo lectura.
  Widget _avisoCandado(String texto) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Icon(Icons.lock_outline, size: 16, color: AppColors.inkMuted),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            texto,
            style: const TextStyle(fontSize: 12, color: AppColors.inkMuted),
          ),
        ),
      ],
    );
  }

  Widget _candado() =>
      const Icon(Icons.lock_outline, size: 18, color: AppColors.inkMuted);

  /// Cómo verá el estudiante las 3 preguntas (solo lectura, sin la correcta).
  Widget _vistaPreviaPreguntas() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.creamDark,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Vista previa: lo que ve el estudiante',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: AppColors.navy900,
            ),
          ),
          const SizedBox(height: 8),
          for (final p in _preguntas) ...[
            Text(
              '${p.orden}. ${p.enunciado.trim().isEmpty ? '(sin enunciado)' : p.enunciado.trim()}',
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 4),
            if (p.esSeleccion)
              for (final o in p.opciones.where((o) => o.trim().isNotEmpty))
                Padding(
                  padding: const EdgeInsets.only(left: 8),
                  child: Text('• $o',
                      style: const TextStyle(
                          fontSize: 12, color: AppColors.inkMuted)),
                ),
            if (p.esVerdaderoFalso)
              const Padding(
                padding: EdgeInsets.only(left: 8),
                child: Text('• Verdadero   • Falso',
                    style: TextStyle(fontSize: 12, color: AppColors.inkMuted)),
              ),
            if (p.esDesarrollo)
              const Padding(
                padding: EdgeInsets.only(left: 8),
                child: Text('Respuesta de texto (10 a 1000 caracteres)',
                    style: TextStyle(fontSize: 12, color: AppColors.inkMuted)),
              ),
            const SizedBox(height: 10),
          ],
        ],
      ),
    );
  }

  /// Desglose junto al campo de presupuesto: se actualiza al escribir.
  ///
  /// Presupuesto (lo que paga la empresa) → lo que recibe el estudiante →
  /// comisión de RUMBO. Se calcula en centavos enteros.
  String _desglosePago() {
    final bruto = int.tryParse(_pagoCtrl.text) ?? 0;
    if (bruto < 1) return '';
    return 'Presupuesto: ${formatoUsd(bruto * 100)} · '
        'El estudiante recibe: ${netoFormateado(bruto)} · '
        'Comisión RUMBO ($kComisionPorcentaje %): ${comisionFormateada(bruto)}';
  }

  Future<void> _elegirFecha() async {
    final hoy = DateTime.now();
    final elegida = await showDatePicker(
      context: context,
      initialDate: _fechaLimite.isBefore(hoy) ? hoy : _fechaLimite,
      firstDate: hoy,
      lastDate: hoy.add(const Duration(days: 365)),
      locale: const Locale('es'),
    );
    if (elegida != null) setState(() => _fechaLimite = elegida);
  }

  /// Bloqueos vigentes en este momento (según el servidor).
  _BloqueosReto _bloqueosDe(RetoFormState state) {
    final editando = widget.retoId != null;
    final estado = state.estadoEdicion;
    return _BloqueosReto(
      camposBasicos: estado?.camposBasicosBloqueados ??
          (editando && _retoEstado != 'borrador'),
      habilidades: estado?.habilidadesBloqueadas ?? _modoBloqueado,
      entregables: estado?.entregablesBloqueados ?? _modoBloqueado,
      preguntas: estado?.preguntasBloqueadas ?? _modoBloqueado,
      seleccionados: estado?.seleccionados ?? 0,
      postulaciones: estado?.postulacionesTotal ?? 0,
      cerrado: estado?.cerradoOCompletado ??
          (editando &&
              (_retoEstado == 'cerrado' || _retoEstado == 'completado')),
    );
  }

  RetoFormulario _formularioActual({required bool publicar}) =>
      RetoFormulario(
        titulo: _tituloCtrl.text,
        descripcion: _descCtrl.text,
        areaSlug: _areaSlug,
        duracionDias: _duracion,
        presupuestoUsd: int.tryParse(_pagoCtrl.text) ?? 0,
        fechaLimite: _fechaLimite,
        cupos: _cupos,
        habilidades: _habilidades,
        entregables: _entregables,
        preguntas: _preguntas,
        publicar: publicar,
      );

  /// JSON que se enviaría ahora mismo (solo lo editable y cambiado).
  Map<String, dynamic> _cambiosActuales({required bool publicar}) =>
      construirCambiosReto(
        original: _originalReto,
        estado: ref.read(retoFormControllerProvider(widget.retoId)).estadoEdicion,
        form: _formularioActual(publicar: publicar),
      );

  Future<void> _guardar({required bool publicar}) async {
    setState(() => _campoConError = null);
    final state = ref.read(retoFormControllerProvider(widget.retoId));
    final bloqueos = _bloqueosDe(state);
    final editando = widget.retoId != null;

    if (!_formKey.currentState!.validate()) {
      AppSnack.error(context, 'Revisa los campos en rojo.');
      return;
    }

    final entregables =
        _entregables.map((e) => e.trim()).where((e) => e.isNotEmpty).toList();

    // Solo se exigen al publicar un reto NUEVO: si ya está publicado, los
    // entregables y las preguntas pueden estar bloqueados.
    if (!editando && publicar && entregables.isEmpty) {
      AppSnack.error(context, 'Agrega al menos 1 entregable para publicar.');
      return;
    }

    if (!editando && publicar &&
        !PreguntasValidador.estanCompletas(_preguntas)) {
      setState(() => _mostrarErroresPreguntas = true);
      AppSnack.error(
        context,
        'Completa las 3 preguntas (el enunciado de 5 a 250 caracteres).',
      );
      return;
    }

    // Cupos: nunca menos que los estudiantes ya seleccionados. El error se
    // muestra junto al campo (en _seccionDatos), no como barra suelta.
    if (_cupos < bloqueos.seleccionados) return;

    // Se arma el JSON en UN solo sitio (construirCambiosReto): solo lo editable
    // y cambiado. Los campos bloqueados no se envían nunca: el servidor los
    // conserva.
    final datos = construirCambiosReto(
      original: _originalReto,
      estado: state.estadoEdicion,
      form: _formularioActual(publicar: publicar),
    );

    final controller =
        ref.read(retoFormControllerProvider(widget.retoId).notifier);
    final error = await controller.guardar(datos, publicar: publicar);

    if (!mounted) return;
    if (error != null) {
      // El servidor devolvió un código: el mensaje se pone JUNTO al campo que
      // lo causó (en rojo), no solo como aviso suelto.
      final codigo =
          ref.read(retoFormControllerProvider(widget.retoId)).codigoError;
      setState(() => _campoConError = _campoDeError(codigo));
      AppSnack.error(context, _mensajeParaElUsuario(error));
      return;
    }
    setState(() => _campoConError = null);
    AppSnack.exito(
      context,
      editando
          ? 'Cambios guardados'
          : (publicar ? 'Reto publicado' : 'Borrador guardado'),
    );
    // Refresca la lista, los contadores y el detalle ANTES de volver: el reto
    // nuevo/editado tiene que aparecer al instante, sin refrescar a mano.
    await refrescarDatosEmpresa(ref, retoId: widget.retoId);
    if (!mounted) return;
    // Al editar se vuelve al detalle del reto, con los datos ya cargados.
    if (editando && widget.retoId != null) {
      context.go('/empresa/retos/${widget.retoId}');
    } else {
      context.go('/empresa/retos');
    }
  }

  /// Errores del servidor que NO corresponden a lo que el usuario tocó.
  ///
  /// Si el servidor tiene la versión vieja de `guardar_reto`, valida el título
  /// (y el área, la duración y el pago) aunque la app ya no los envíe: ve un
  /// título vacío y responde TITULO_INVALIDO. Ahí no hay que decirle al
  /// usuario "el título debe tener…" (ni puede tocarlo).
  ///
  /// Devuelve qué campo debe mostrar el error junto a él (o null si es general).
  String? _campoDeError(String? codigo) => switch (codigo) {
        'CUPOS_INVALIDOS' => 'cupos',
        'FECHA_INVALIDA' => 'fecha',
        'ENTREGABLES_INVALIDOS' => 'entregables',
        _ => null,
      };

  /// Mensaje de error en ROJO, JUNTO al campo que lo causó.
  Widget _errorDeCampo(String texto) => Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Text(
          texto,
          style: const TextStyle(color: AppSnackColors.error, fontSize: 12),
        ),
      );
  String _mensajeParaElUsuario(String error) {
    const falsosPositivos = <String>[
      'El título debe tener entre 5 y 120 caracteres.',
      'Elige un área.',
      'La duración debe ser de 1 a 7 días.',
      'Escribe un pago válido en USD.',
    ];
    if (falsosPositivos.contains(error)) {
      debugPrint(
        '[reto-form] el servidor rechazó por un campo bloqueado: $error. '
        'Probablemente la función guardar_reto sea la versión vieja.',
      );
      return 'No pudimos guardar los cambios. Intenta de nuevo.';
    }
    return error;
  }
}

/// Bloqueos del formulario, ya resueltos desde `estado_edicion_reto`.
class _BloqueosReto {
  const _BloqueosReto({
    required this.camposBasicos,
    required this.habilidades,
    required this.entregables,
    required this.preguntas,
    required this.seleccionados,
    required this.postulaciones,
    required this.cerrado,
  });

  final bool camposBasicos;
  final bool habilidades;
  final bool entregables;
  final bool preguntas;
  final int seleccionados;
  final int postulaciones;
  final bool cerrado;
}

/// Selector de habilidades para el formulario de empresa: escribe y elige del
/// catálogo, con chips para quitar.
class _HabilidadesForm extends StatefulWidget {
  const _HabilidadesForm({
    required this.enabled,
    required this.seleccionadas,
    required this.onChanged,
  });
  final bool enabled;
  final List<String> seleccionadas;
  final ValueChanged<List<String>> onChanged;

  /// Catálogo de habilidades como `(slug, nombre)`.
  ///
  /// El **slug** es lo que espera la función `guardar_reto` en Supabase
  /// (`habilidades.slug`); el **nombre** es lo que ve y escribe el usuario.
  /// Antes el formulario enviaba nombres y la BD no encontraba ninguno, así
  /// que las habilidades se guardaban vacías sin avisar.
  static const _catalogo = <(String, String)>[
    ('excel', 'Excel'),
    ('tablas-dinamicas', 'Tablas dinámicas'),
    ('power-bi', 'Power BI'),
    ('analisis-datos', 'Análisis de datos'),
    ('sql', 'SQL'),
    ('python', 'Python'),
    ('html', 'HTML'),
    ('css', 'CSS'),
    ('javascript', 'JavaScript'),
    ('flutter', 'Flutter'),
    ('figma', 'Figma'),
    ('canva', 'Canva'),
    ('branding', 'Branding'),
    ('redes-sociales', 'Redes sociales'),
    ('seo', 'SEO'),
    ('redaccion', 'Redacción'),
    ('investigacion', 'Investigación'),
    ('presentaciones', 'Presentaciones'),
  ];

  /// Nombre legible de un slug. Si el slug no está en el catálogo (por
  /// ejemplo un valor viejo guardado en la BD), se muestra tal cual.
  static String _nombreDe(String slug) {
    for (final (s, n) in _catalogo) {
      if (s == slug) return n;
    }
    return slug;
  }

  /// Slug correspondiente a un nombre del catálogo ('' si no existe).
  static String _slugDe(String nombre) {
    for (final (s, n) in _catalogo) {
      if (n == nombre) return s;
    }
    return '';
  }

  @override
  State<_HabilidadesForm> createState() => _HabilidadesFormState();
}

class _HabilidadesFormState extends State<_HabilidadesForm> {
  final _controller = TextEditingController();
  final _focusNode = FocusNode();

  @override
  void dispose() {
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (widget.seleccionadas.isNotEmpty) ...[
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final h in widget.seleccionadas)
                InputChip(
                  label: Text(_HabilidadesForm._nombreDe(h)),
                  onDeleted: widget.enabled
                      ? () => widget.onChanged(
                            widget.seleccionadas.where((x) => x != h).toList(),
                          )
                      : null,
                  deleteIconColor: AppColors.navy900,
                  backgroundColor: AppColors.yellowSoft,
                  labelStyle: const TextStyle(
                    fontSize: 13,
                    color: AppColors.navy900,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
        ],
        RawAutocomplete<String>(
          textEditingController: _controller,
          focusNode: _focusNode,
          optionsBuilder: (texto) {
            final consulta = texto.text.toLowerCase();
            // Se compara por nombre (lo que escribe el usuario) y se devuelve
            // el nombre para mostrarlo en la lista de opciones.
            return _HabilidadesForm._catalogo
                .where((e) {
                  return _sinTildes(e.$2.toLowerCase())
                      .contains(_sinTildes(consulta));
                })
                .map((e) => e.$2)
                .toList();
          },
          onSelected: (opcion) {
            _controller.clear();
            final slug = _HabilidadesForm._slugDe(opcion);
            if (slug.isEmpty) return;
            if (!widget.seleccionadas.contains(slug) &&
                widget.seleccionadas.length < 8) {
              widget.onChanged([...widget.seleccionadas, slug]);
            }
          },
          fieldViewBuilder: (context, ctrl, foco, onSubmitted) => TextFormField(
            controller: ctrl,
            focusNode: foco,
            enabled: widget.enabled,
            decoration: InputDecoration(
              labelText: 'Habilidades',
              helperText: '${widget.seleccionadas.length} de 8',
              prefixIcon: const Icon(Icons.psychology_outlined),
            ),
          ),
          optionsViewBuilder: (context, onSelected, opciones) => Align(
            alignment: Alignment.topLeft,
            child: Material(
              elevation: 4,
              child: ConstrainedBox(
                constraints:
                    const BoxConstraints(maxHeight: 240, maxWidth: 360),
                child: ListView(
                  shrinkWrap: true,
                  children: [
                    for (final o in opciones)
                      ListTile(
                        dense: true,
                        title: Text(o),
                        onTap: () => onSelected(o),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

String _sinTildes(String s) => s
    .replaceAll('á', 'a')
    .replaceAll('é', 'e')
    .replaceAll('í', 'i')
    .replaceAll('ó', 'o')
    .replaceAll('ú', 'u');

/// Esqueleto del formulario de edición mientras llegan los datos del reto.
class _EsqueletoFormulario extends StatelessWidget {
  const _EsqueletoFormulario();

  @override
  Widget build(BuildContext context) {
    const gris = Color(0xFFE5E7EB);
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1120),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(width: 260, height: 34, color: gris),
              const SizedBox(height: 24),
              for (var i = 0; i < 4; i++) ...[
                Container(
                  height: 110,
                  width: double.infinity,
                  color: gris,
                ),
                const SizedBox(height: 16),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
