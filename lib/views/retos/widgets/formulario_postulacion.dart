import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/preguntas_validador.dart';
import '../../../models/pregunta_reto.dart';

/// Resumen de las preguntas para el panel del reto, por ejemplo
/// "2 de selección y 1 de desarrollo · ~2 min".
String resumenPreguntas(List<PreguntaReto> preguntas) {
  final sel = preguntas.where((p) => p.esSeleccion).length;
  final vf = preguntas.where((p) => p.esVerdaderoFalso).length;
  final des = preguntas.where((p) => p.esDesarrollo).length;
  final partes = <String>[
    if (sel > 0) '$sel de selección',
    if (vf > 0) '$vf de verdadero o falso',
    if (des > 0) '$des de desarrollo',
  ];
  final minutos = (preguntas.length * 0.7).ceil().clamp(1, 10);
  return '${partes.join(' y ')} · ~$minutos min';
}

/// Abre el formulario de postulación: hoja inferior en móvil, diálogo en
/// escritorio. Devuelve las respuestas `{orden, respuesta}` o null si cancela.
Future<List<Map<String, dynamic>>?> mostrarFormularioPostulacion(
  BuildContext context,
  List<PreguntaReto> preguntas,
) {
  final ancho = MediaQuery.of(context).size.width;
  if (ancho < 640) {
    return showModalBottomSheet<List<Map<String, dynamic>>>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _FormularioPostulacion(preguntas: preguntas),
    );
  }
  return showDialog<List<Map<String, dynamic>>>(
    context: context,
    builder: (_) => Dialog(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560, maxHeight: 640),
        child: _FormularioPostulacion(preguntas: preguntas),
      ),
    ),
  );
}

class _FormularioPostulacion extends StatefulWidget {
  const _FormularioPostulacion({required this.preguntas});

  final List<PreguntaReto> preguntas;

  @override
  State<_FormularioPostulacion> createState() => _FormularioPostulacionState();
}

class _FormularioPostulacionState extends State<_FormularioPostulacion> {
  final _controladores = <int, TextEditingController>{};
  final _seleccion = <int, String>{};
  String? _error;
  bool _enviando = false;

  @override
  void initState() {
    super.initState();
    for (final p in widget.preguntas) {
      if (p.esDesarrollo) {
        _controladores[p.orden] = TextEditingController();
      }
    }
  }

  @override
  void dispose() {
    for (final c in _controladores.values) {
      c.dispose();
    }
    super.dispose();
  }

  bool _esValida(PreguntaReto p) {
    if (p.esSeleccion) {
      final v = _seleccion[p.orden];
      return v != null && p.opciones.contains(v);
    }
    if (p.esVerdaderoFalso) {
      return _seleccion[p.orden] != null;
    }
    return PreguntasValidador.respuesta(
          p,
          _controladores[p.orden]?.text ?? '',
        ) ==
        null;
  }

  bool get _todasValidas => widget.preguntas.every(_esValida);

  void _enviar() {
    if (!_todasValidas || _enviando) return;
    setState(() => _enviando = true);
    final respuestas = <Map<String, dynamic>>[
      for (final p in widget.preguntas)
        {
          'orden': p.orden,
          'respuesta': p.esDesarrollo
              ? (_controladores[p.orden]?.text ?? '').trim()
              : (_seleccion[p.orden] ?? '').trim(),
        },
    ];
    Navigator.pop(context, respuestas);
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding:
            EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Antes de postularte',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: AppColors.navy900,
                      ),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Responde estas 3 preguntas. La empresa las verá al elegir '
                      'a la persona del reto.',
                      style: TextStyle(fontSize: 13, color: AppColors.inkMuted),
                    ),
                    const SizedBox(height: 16),
                    for (final p in widget.preguntas) ..._bloque(p),
                    if (_error != null) ...[
                      const SizedBox(height: 8),
                      Text(
                        _error!,
                        style: const TextStyle(
                            fontSize: 12, color: AppColors.error),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
              child: Row(
                children: [
                  Expanded(
                    child: TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text('Cancelar'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.success,
                        foregroundColor: Colors.white,
                        minimumSize: const Size.fromHeight(48),
                      ),
                      onPressed: _todasValidas ? _enviar : null,
                      child: const Text('Enviar postulación'),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _bloque(PreguntaReto p) {
    return [
      Text(
        '${p.orden}. ${p.enunciado}',
        style: const TextStyle(fontWeight: FontWeight.w700),
      ),
      const SizedBox(height: 8),
      if (p.esSeleccion)
        for (final opcion in p.opciones)
          RadioListTile<String>(
            key: ValueKey('post-${p.orden}-$opcion'),
            value: opcion,
            groupValue: _seleccion[p.orden],
            title: Text(opcion, style: const TextStyle(fontSize: 13)),
            contentPadding: EdgeInsets.zero,
            dense: true,
            onChanged: (v) => setState(() => _seleccion[p.orden] = v ?? ''),
          ),
      if (p.esVerdaderoFalso)
        Row(
          children: [
            _botonVf('Verdadero', Icons.check, p),
            const SizedBox(width: 8),
            _botonVf('Falso', Icons.close, p),
          ],
        ),
      if (p.esDesarrollo)
        TextField(
          controller: _controladores[p.orden],
          maxLength: PreguntasValidador.desarrolloMax,
          maxLines: 4,
          decoration: const InputDecoration(
            hintText: 'Escribe tu respuesta',
            helperText:
                'Escribe al menos ${PreguntasValidador.desarrolloMin} caracteres',
            isDense: true,
          ),
          onChanged: (_) => setState(() {}),
        ),
      const SizedBox(height: 12),
    ];
  }

  Widget _botonVf(String texto, IconData icono, PreguntaReto p) {
    final sel = _seleccion[p.orden] == texto;
    return Expanded(
      child: SizedBox(
        height: 48,
        child: OutlinedButton.icon(
          style: OutlinedButton.styleFrom(
            backgroundColor: sel ? AppColors.navy800 : null,
            foregroundColor: sel ? Colors.white : AppColors.navy900,
            side: BorderSide(
              color: sel ? AppColors.navy800 : AppColors.line,
              width: sel ? 2 : 1,
            ),
          ),
          onPressed: () => setState(() => _seleccion[p.orden] = texto),
          icon: Icon(icono, size: 18),
          label: Text(texto),
        ),
      ),
    );
  }
}
