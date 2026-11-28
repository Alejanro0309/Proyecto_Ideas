import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/preguntas_validador.dart';
import '../../../models/pregunta_reto.dart';

/// Tarjeta editable de una pregunta del reto.
///
/// Controla sus propios controladores (uno por opción) y los libera en dispose.
/// Avisa cada cambio al formulario con `onChanged`.
class PreguntaRetoCard extends StatefulWidget {
  const PreguntaRetoCard({
    super.key,
    required this.pregunta,
    required this.onChanged,
    required this.onElegirSugerida,
    this.bloqueado = false,
    this.mostrarError = false,
  });

  final PreguntaReto pregunta;
  final ValueChanged<PreguntaReto> onChanged;
  final VoidCallback onElegirSugerida;
  final bool bloqueado;
  final bool mostrarError;

  @override
  State<PreguntaRetoCard> createState() => _PreguntaRetoCardState();
}

class _PreguntaRetoCardState extends State<PreguntaRetoCard> {
  late final TextEditingController _enunciadoCtrl;
  late List<TextEditingController> _opcionCtrls;

  @override
  void initState() {
    super.initState();
    _enunciadoCtrl = TextEditingController(text: widget.pregunta.enunciado);
    _opcionCtrls = [
      for (final o in widget.pregunta.opciones) TextEditingController(text: o),
    ];
  }

  // No hay didUpdateWidget: el formulario cambia la clave de la tarjeta
  // (ValueKey) cuando reemplaza el contenido desde fuera (sugeridas o las 3
  // recomendadas), asi que el estado se recrea limpio. Los cambios locales
  // (escribir, agregar/quitar opciones, cambiar de tipo) se manejan aqui.

  void _reconstruirOpciones(List<String> opciones) {
    for (final c in _opcionCtrls) {
      c.dispose();
    }
    _opcionCtrls = [
      for (final o in opciones) TextEditingController(text: o),
    ];
  }

  @override
  void dispose() {
    _enunciadoCtrl.dispose();
    for (final c in _opcionCtrls) {
      c.dispose();
    }
    super.dispose();
  }

  void _emitir({
    TipoPregunta? tipo,
    String? correcta,
    bool limpiarCorrecta = false,
  }) {
    widget.onChanged(widget.pregunta.copyWith(
      tipo: tipo,
      enunciado: _enunciadoCtrl.text,
      opciones: [for (final c in _opcionCtrls) c.text],
      correcta: correcta,
      limpiarCorrecta: limpiarCorrecta,
    ));
  }

  Future<void> _cambiarTipo(TipoPregunta nuevo) async {
    if (nuevo == widget.pregunta.tipo) return;
    final hayContenido =
        widget.pregunta.opciones.any((o) => o.trim().isNotEmpty) ||
            widget.pregunta.tieneClave;
    if (hayContenido && !widget.bloqueado) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Cambiar el tipo'),
          content: const Text('Se borrarán las opciones. ¿Continuar?'),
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
    final opciones = nuevo == TipoPregunta.seleccionSimple
        ? const ['', '']
        : const <String>[];
    widget.onChanged(widget.pregunta.copyWith(
      tipo: nuevo,
      opciones: opciones,
      limpiarCorrecta: true,
    ));
    setState(() => _reconstruirOpciones(opciones));
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.pregunta;
    final error = widget.mostrarError ? PreguntasValidador.errorDe(p) : null;
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        border: Border.all(color: AppColors.line),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Pregunta ${p.orden}',
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: AppColors.navy900,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              for (final t in TipoPregunta.todos)
                ChoiceChip(
                  label: Text(t.etiqueta),
                  selected: p.tipo == t,
                  onSelected: widget.bloqueado ? null : (_) => _cambiarTipo(t),
                ),
            ],
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _enunciadoCtrl,
            enabled: !widget.bloqueado,
            maxLength: PreguntasValidador.enunciadoMax,
            decoration: const InputDecoration(
              labelText: 'Enunciado',
              counterText: '',
            ),
            onChanged: (_) => _emitir(),
          ),
          const SizedBox(height: 4),
          Text(
            '${_enunciadoCtrl.text.trim().length}/'
            '${PreguntasValidador.enunciadoMax}',
            style: const TextStyle(fontSize: 11, color: AppColors.inkMuted),
          ),
          const SizedBox(height: 8),
          if (p.esSeleccion) ..._opciones(),
          if (p.esVerdaderoFalso) ..._verdaderoFalso(),
          if (p.esDesarrollo) ...[
            const SizedBox(height: 4),
            const Text(
              'El estudiante escribirá su respuesta '
              '(${PreguntasValidador.desarrolloMin} a '
              '${PreguntasValidador.desarrolloMax} caracteres).',
              style: TextStyle(fontSize: 12, color: AppColors.inkMuted),
            ),
          ],
          if (error != null) ...[
            const SizedBox(height: 8),
            Text(
              error,
              style: const TextStyle(fontSize: 12, color: AppColors.error),
            ),
          ],
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: widget.bloqueado ? null : widget.onElegirSugerida,
            icon: const Icon(Icons.search, size: 18),
            label: const Text('Elegir de las sugeridas'),
          ),
        ],
      ),
    );
  }

  bool _esRepetida(int j) {
    final texto = _opcionCtrls[j].text.trim().toLowerCase();
    if (texto.isEmpty) return false;
    return _opcionCtrls
            .where((c) => c.text.trim().toLowerCase() == texto)
            .length >
        1;
  }

  List<Widget> _opciones() {
    final p = widget.pregunta;
    return [
      const SizedBox(height: 8),
      for (var j = 0; j < _opcionCtrls.length; j++)
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              SizedBox(
                width: 48,
                height: 48,
                child: Radio<String>(
                  value: _opcionCtrls[j].text,
                  groupValue: p.correcta,
                  toggleable: true,
                  onChanged: widget.bloqueado
                      ? null
                      : (v) => _emitir(
                            correcta: v,
                            limpiarCorrecta: v == null,
                          ),
                ),
              ),
              Expanded(
                child: TextFormField(
                  controller: _opcionCtrls[j],
                  enabled: !widget.bloqueado,
                  maxLength: PreguntasValidador.opcionMax,
                  decoration: InputDecoration(
                    labelText: 'Opción ${j + 1}',
                    counterText: '',
                    errorText: _esRepetida(j) ? 'Repetida' : null,
                  ),
                  onChanged: (_) => _emitir(),
                ),
              ),
              if (_opcionCtrls.length > PreguntasValidador.opcionesMin &&
                  !widget.bloqueado)
                SizedBox(
                  width: 48,
                  height: 48,
                  child: IconButton(
                    icon: const Icon(Icons.close, size: 18),
                    onPressed: () {
                      setState(() => _opcionCtrls.removeAt(j).dispose());
                      _emitir();
                    },
                  ),
                ),
            ],
          ),
        ),
      if (_opcionCtrls.length < PreguntasValidador.opcionesMax &&
          !widget.bloqueado)
        TextButton.icon(
          onPressed: () {
            setState(() => _opcionCtrls.add(TextEditingController()));
            _emitir();
          },
          icon: const Icon(Icons.add, size: 18),
          label: Text(
            'Agregar opción (${_opcionCtrls.length} de '
            '${PreguntasValidador.opcionesMax})',
          ),
        ),
      const SizedBox(height: 4),
      const Text(
        'Si marcas una, verás ✓ o ✗ en cada candidato. El estudiante no la ve.',
        style: TextStyle(fontSize: 12, color: AppColors.inkMuted),
      ),
    ];
  }

  List<Widget> _verdaderoFalso() {
    final p = widget.pregunta;
    return [
      const SizedBox(height: 8),
      Row(
        children: [
          _opcionFija('Verdadero', Icons.check_circle_outline),
          const SizedBox(width: 8),
          _opcionFija('Falso', Icons.cancel_outlined),
        ],
      ),
      const SizedBox(height: 12),
      const Text(
        'Respuesta correcta',
        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
      ),
      const SizedBox(height: 4),
      Wrap(
        spacing: 8,
        children: [
          for (final v in const ['Verdadero', 'Falso'])
            ChoiceChip(
              label: Text(v),
              selected: p.correcta == v,
              onSelected: widget.bloqueado ? null : (_) => _emitir(correcta: v),
            ),
          ChoiceChip(
            label: const Text('Sin respuesta correcta'),
            selected: !p.tieneClave,
            onSelected:
                widget.bloqueado ? null : (_) => _emitir(limpiarCorrecta: true),
          ),
        ],
      ),
      const SizedBox(height: 4),
      const Text(
        'Si marcas una, verás ✓ o ✗ en cada candidato. El estudiante no la ve.',
        style: TextStyle(fontSize: 12, color: AppColors.inkMuted),
      ),
    ];
  }

  Widget _opcionFija(String texto, IconData icono) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 12),
        decoration: BoxDecoration(
          border: Border.all(color: AppColors.line),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          children: [
            Icon(icono, size: 18, color: AppColors.inkMuted),
            const SizedBox(width: 8),
            Expanded(child: Text(texto)),
          ],
        ),
      ),
    );
  }
}
