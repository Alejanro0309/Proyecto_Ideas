import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../controllers/providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../models/pregunta_reto.dart';
import '../../../models/pregunta_sugerida.dart';
import '../../retos/widgets/filtros_retos_bar.dart' show normalizarTexto;

/// Abre el banco de sugeridas: hoja inferior en móvil, diálogo en escritorio.
Future<PreguntaSugerida?> mostrarPreguntasSugeridas(
  BuildContext context, {
  required String? areaSlug,
  required String areaNombre,
  required Set<String> enunciadosUsados,
}) {
  final ancho = MediaQuery.of(context).size.width;
  if (ancho < 640) {
    return showModalBottomSheet<PreguntaSugerida>(
      context: context,
      isScrollControlled: true,
      builder: (_) => PreguntasSugeridasSheet(
        areaSlug: areaSlug,
        areaNombre: areaNombre,
        enunciadosUsados: enunciadosUsados,
      ),
    );
  }
  return showDialog<PreguntaSugerida>(
    context: context,
    builder: (_) => Dialog(
      child: SizedBox(
        width: 640,
        height: 720,
        child: PreguntasSugeridasSheet(
          areaSlug: areaSlug,
          areaNombre: areaNombre,
          enunciadosUsados: enunciadosUsados,
        ),
      ),
    ),
  );
}

class PreguntasSugeridasSheet extends ConsumerStatefulWidget {
  const PreguntasSugeridasSheet({
    super.key,
    required this.areaSlug,
    required this.areaNombre,
    required this.enunciadosUsados,
  });

  final String? areaSlug;
  final String areaNombre;
  final Set<String> enunciadosUsados;

  @override
  ConsumerState<PreguntasSugeridasSheet> createState() =>
      _PreguntasSugeridasSheetState();
}

class _PreguntasSugeridasSheetState
    extends ConsumerState<PreguntasSugeridasSheet> {
  final _busquedaCtrl = TextEditingController();
  final _foco = FocusNode();
  TipoPregunta? _tipo;

  /// 'general' | 'area' | 'todas'.
  late String _modoCategoria;

  @override
  void initState() {
    super.initState();
    final areaEsGeneral = normalizarTexto(widget.areaSlug ?? '') == 'general' ||
        normalizarTexto(widget.areaNombre) == 'general';
    _modoCategoria =
        (widget.areaSlug == null || areaEsGeneral) ? 'general' : 'area';
  }

  @override
  void dispose() {
    _busquedaCtrl.dispose();
    _foco.dispose();
    super.dispose();
  }

  bool _esArea(PreguntaSugerida s) =>
      s.areaSlug != null &&
      normalizarTexto(s.areaSlug!) == normalizarTexto(widget.areaSlug ?? '');

  List<PreguntaSugerida> _filtradas(List<PreguntaSugerida> todas) {
    final palabras = normalizarTexto(_busquedaCtrl.text)
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .toList();
    final base = todas.where((s) {
      if (_tipo != null && s.tipo != _tipo) return false;
      if (_modoCategoria == 'general' &&
          normalizarTexto(s.categoria) != 'general') {
        return false;
      }
      if (_modoCategoria == 'area' &&
          !_esArea(s) &&
          normalizarTexto(s.categoria) != 'general') {
        return false;
      }
      if (palabras.isEmpty) return true;
      final texto = normalizarTexto(s.enunciado);
      return palabras.every((p) => texto.contains(p));
    }).toList();
    base.sort((a, b) {
      final aArea = _esArea(a) ? 0 : 1;
      final bArea = _esArea(b) ? 0 : 1;
      if (aArea != bArea) return aArea - bArea;
      return a.orden.compareTo(b.orden);
    });
    return base;
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(preguntasSugeridasProvider);
    final areaEsGeneral = normalizarTexto(widget.areaSlug ?? '') == 'general' ||
        normalizarTexto(widget.areaNombre) == 'general';
    return SafeArea(
      child: Padding(
        padding:
            EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 8, 4),
              child: Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Preguntas sugeridas',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: AppColors.navy900,
                      ),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: TextField(
                controller: _busquedaCtrl,
                focusNode: _foco,
                autofocus: true,
                onChanged: (_) => setState(() {}),
                decoration: const InputDecoration(
                  hintText: 'Buscar pregunta',
                  prefixIcon: Icon(Icons.search),
                  isDense: true,
                ),
              ),
            ),
            const SizedBox(height: 8),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  _chipTipo(null, 'Todas'),
                  for (final t in TipoPregunta.todos) _chipTipo(t, t.etiqueta),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  _chipCategoria('general', 'General'),
                  if (!areaEsGeneral) _chipCategoria('area', widget.areaNombre),
                  _chipCategoria('todas', 'Ver todas'),
                ],
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: async.when(
                loading: () => _esqueletos(),
                error: (_, __) => _error(),
                data: (todas) {
                  final lista = _filtradas(todas);
                  if (lista.isEmpty) return _vacio();
                  return ListView.builder(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    itemCount: lista.length,
                    itemBuilder: (_, i) => _fila(lista[i]),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _chipTipo(TipoPregunta? t, String texto) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ChoiceChip(
        label: Text(texto),
        selected: _tipo == t,
        onSelected: (_) => setState(() => _tipo = t),
      ),
    );
  }

  Widget _chipCategoria(String valor, String texto) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ChoiceChip(
        label: Text(texto),
        selected: _modoCategoria == valor,
        onSelected: (_) => setState(() => _modoCategoria = valor),
      ),
    );
  }

  Widget _fila(PreguntaSugerida s) {
    final usada = widget.enunciadosUsados.contains(s.enunciado.trim());
    return ListTile(
      enabled: !usada,
      onTap: usada ? null : () => Navigator.pop(context, s),
      leading: Container(
        width: 84,
        padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 4),
        decoration: BoxDecoration(
          color: AppColors.creamDark,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(
          s.tipo.etiqueta,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w700),
        ),
      ),
      title: Text(s.enunciado),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (s.esSeleccion && s.opciones.isNotEmpty)
            Text(
              s.opciones.join(' · '),
              style: const TextStyle(fontSize: 11, color: AppColors.inkMuted),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          if (s.tieneClave)
            const Text(
              'Incluye respuesta correcta',
              style: TextStyle(fontSize: 11, color: AppColors.success),
            ),
        ],
      ),
      trailing: usada
          ? const Chip(
              label: Text('Ya usada', style: TextStyle(fontSize: 11)),
              visualDensity: VisualDensity.compact,
            )
          : null,
    );
  }

  Widget _esqueletos() {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        for (var i = 0; i < 5; i++) ...[
          const _Esqueleto(),
          const SizedBox(height: 12),
        ],
      ],
    );
  }

  Widget _error() {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text('No pudimos cargar las sugeridas'),
          const SizedBox(height: 8),
          FilledButton(
            onPressed: () => ref.invalidate(preguntasSugeridasProvider),
            child: const Text('Reintentar'),
          ),
        ],
      ),
    );
  }

  Widget _vacio() {
    return const Center(
      child: Padding(
        padding: EdgeInsets.all(24),
        child: Text(
          'No hay sugeridas disponibles. Escribe tu propia pregunta.',
          textAlign: TextAlign.center,
        ),
      ),
    );
  }
}

class _Esqueleto extends StatelessWidget {
  const _Esqueleto();

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 64,
      decoration: BoxDecoration(
        color: AppColors.line,
        borderRadius: BorderRadius.circular(10),
      ),
    );
  }
}
