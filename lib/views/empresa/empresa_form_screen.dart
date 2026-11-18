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
import '../../../utils/fecha_es.dart';
import 'widgets/pregunta_reto_card.dart';
import 'widgets/preguntas_sugeridas_sheet.dart';
import '../widgets/rumbo_card.dart';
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

  List<PreguntaReto> _preguntas = [];
  bool _modoBloqueado = false;
  bool _cargado = false;
  bool _mostrarErroresPreguntas = false;
  int _versionPreguntas = 0;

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
      _cargado = true;
      _versionPreguntas++;
    });
  }

  @override
  void initState() {
    super.initState();
    _preguntas = _preguntasVacias();
    _cargar();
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
                          onPressed: () => context.go('/empresa/retos'),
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
                    _BannerError(mensaje: state.errorMessage!),
                    const SizedBox(height: 16),
                  ],
                  if (_modoBloqueado) ...[
                    _BannerBloqueado(),
                    const SizedBox(height: 16),
                  ],
                  _seccionDatos(areasAsync),
                  const SizedBox(height: 24),
                  _seccionEntregables(),
                  const SizedBox(height: 24),
                  _seccionPreguntas(),
                  const SizedBox(height: 24),
                  // Barra de acciones (antes era bottomNavigationBar). En el
                  // teléfono se apilan: dos botones de ancho completo son más
                  // fáciles de alcanzar con el pulgar y ninguna etiqueta se
                  // corta.
                  () {
                    final borrador = OutlinedButton(
                      onPressed: state.isSaving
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
                      onPressed: state.isSaving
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

  Widget _seccionDatos(AsyncValue<List<Area>> areasAsync) {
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
            controller: _tituloCtrl,
            enabled: !_modoBloqueado,
            maxLength: 120,
            decoration: const InputDecoration(
              labelText: 'Título',
              helperText: 'Entre 5 y 120 caracteres',
            ),
            validator: (v) {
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
              onChanged:
                  _modoBloqueado ? null : (v) => setState(() => _areaSlug = v),
              decoration: const InputDecoration(labelText: 'Área'),
              validator: (v) => v == null ? 'Elige un área.' : null,
            ),
          ),
          const SizedBox(height: 16),
          _HabilidadesForm(
            enabled: !_modoBloqueado,
            seleccionadas: _habilidades,
            onChanged: (h) => setState(() => _habilidades = h),
          ),
          const SizedBox(height: 16),
          TextFormField(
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
              onChanged: _modoBloqueado
                  ? null
                  : (v) => setState(() => _duracion = v ?? 3),
              decoration: const InputDecoration(
                labelText: 'Duración',
                helperText: 'Días que tendrá el estudiante para entregar',
              ),
            );
            final presupuesto = Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextFormField(
                  controller: _pagoCtrl,
                  enabled: !_modoBloqueado,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Presupuesto',
                    prefixText: 'US\$ ',
                    helperText: 'Lo que paga la empresa',
                  ),
                  onChanged: _modoBloqueado ? null : (_) => setState(() {}),
                  validator: (v) {
                    final n = int.tryParse(v ?? '');
                    if (n == null || n < 1)
                      return 'Escribe un pago válido en USD.';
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
        ],
      ),
    );
  }

  Widget _seccionEntregables() {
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
          const Text(
            'Escribe lo que debe entregar el estudiante. Lo marcará como una lista de '
            'pendientes.',
            style: TextStyle(fontSize: 13, color: AppColors.inkMuted),
          ),
          const SizedBox(height: 16),
          for (var i = 0; i < _entregables.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      initialValue: _entregables[i],
                      enabled: !_modoBloqueado,
                      maxLength: 140,
                      onChanged: (v) => _entregables[i] = v,
                      decoration: InputDecoration(
                        labelText: 'Entregable ${i + 1}',
                        suffixIcon: _entregables.length > 1
                            ? IconButton(
                                icon: const Icon(Icons.close, size: 18),
                                onPressed: _modoBloqueado
                                    ? null
                                    : () => setState(
                                        () => _entregables.removeAt(i)),
                              )
                            : null,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          Text('${_entregables.length} de 8'),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: _modoBloqueado || _entregables.length >= 8
                ? null
                : () => setState(() => _entregables.add('')),
            icon: const Icon(Icons.add),
            label: const Text('Agregar entregable'),
          ),
        ],
      ),
    );
  }

  Widget _seccionPreguntas() {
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
          const Text(
            'Estas preguntas te ayudan a decidir quién es la persona indicada. '
            'Los estudiantes las responden al postularse.',
            style: TextStyle(fontSize: 13, color: AppColors.inkMuted),
          ),
          const SizedBox(height: 16),
          OutlinedButton(
            onPressed: _modoBloqueado ? null : _usarLas3Recomendadas,
            child: const Text('Usar las 3 recomendadas'),
          ),
          const SizedBox(height: 16),
          for (var i = 0; i < _preguntas.length; i++)
            PreguntaRetoCard(
              key: ValueKey('pregunta-$i-$_versionPreguntas'),
              pregunta: _preguntas[i],
              bloqueado: _modoBloqueado,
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

  Future<void> _guardar({required bool publicar}) async {
    if (!_formKey.currentState!.validate()) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Revisa los campos en rojo.')),
      );
      return;
    }

    final entregables =
        _entregables.map((e) => e.trim()).where((e) => e.isNotEmpty).toList();
    if (publicar && entregables.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('Agrega al menos 1 entregable para publicar.')),
      );
      return;
    }

    if (publicar && !PreguntasValidador.estanCompletas(_preguntas)) {
      setState(() => _mostrarErroresPreguntas = true);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
              'Completa las 3 preguntas (el enunciado de 5 a 250 caracteres).'),
        ),
      );
      return;
    }

    final datos = <String, dynamic>{
      'titulo': _tituloCtrl.text.trim(),
      'descripcion': _descCtrl.text.trim(),
      'area_slug': _areaSlug,
      'habilidades': _habilidades,
      'duracion_dias': _duracion,
      'presupuesto_usd': int.tryParse(_pagoCtrl.text) ?? 0,
      'fecha_limite': _fechaLimite.toIso8601String().split('T').first,
      'cupos': _cupos,
      'entregables': entregables,
      // Al publicar van las 3; en borrador solo las completas.
      'preguntas': [
        for (final p in _preguntas)
          if (publicar || PreguntasValidador.completa(p))
            p.copyWith(enunciado: p.enunciado.trim()).toJson(),
      ],
    };

    final controller =
        ref.read(retoFormControllerProvider(widget.retoId).notifier);
    final error = await controller.guardar(datos, publicar: publicar);

    if (!mounted) return;
    if (error != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error)),
      );
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(publicar ? 'Reto publicado' : 'Borrador guardado'),
        backgroundColor: AppColors.success,
        behavior: SnackBarBehavior.floating,
      ),
    );
    context.go('/empresa/retos');
  }
}

class _BannerError extends StatelessWidget {
  const _BannerError({required this.mensaje});
  final String mensaje;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.dangerBg,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        mensaje,
        style: const TextStyle(fontSize: 13, color: AppColors.error),
      ),
    );
  }
}

class _BannerBloqueado extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.yellowSoft,
        borderRadius: BorderRadius.circular(12),
      ),
      child: const Text(
        'Este reto ya tiene estudiantes seleccionados. Solo puedes editar la '
        'descripción, la fecha límite y los cupos.',
        style: TextStyle(fontSize: 13, color: AppColors.amberText),
      ),
    );
  }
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
