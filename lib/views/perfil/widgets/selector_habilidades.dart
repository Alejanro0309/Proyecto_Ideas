import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../models/perfil_estudiante.dart';
import 'campo_perfil.dart';

/// Selector de habilidades con búsqueda y chips, reutilizable.
///
/// Se comporta igual que el autocompletado del filtro de "Explorar retos", pero
/// desacoplado de `RetosController` para poder usarse en el perfil.
class SelectorHabilidades extends StatefulWidget {
  const SelectorHabilidades({
    super.key,
    required this.catalogo,
    required this.seleccionados,
    required this.onToggle,
    required this.limite,
    this.textoContador,
    this.mensajeLimite,
    this.error,
  });

  final List<HabilidadPerfil> catalogo;
  final List<HabilidadPerfil> seleccionados;
  final ValueChanged<HabilidadPerfil> onToggle;
  final int limite;

  /// P. ej. "2 de 5".
  final String? textoContador;
  final String? mensajeLimite;
  final String? error;

  @override
  State<SelectorHabilidades> createState() => _SelectorHabilidadesState();
}

class _SelectorHabilidadesState extends State<SelectorHabilidades> {
  final _textCtrl = TextEditingController();
  final _focus = FocusNode();

  @override
  void dispose() {
    _textCtrl.dispose();
    _focus.dispose();
    super.dispose();
  }

  List<HabilidadPerfil> _opciones(String query) {
    final q = _normalizar(query);
    final ELEGIDAS = widget.seleccionados.map((h) => h.id).toSet();
    return widget.catalogo.where((h) {
      if (ELEGIDAS.contains(h.id)) return false;
      return q.isEmpty || _normalizar(h.nombre).contains(q);
    }).toList();
  }

  static String _normalizar(String s) => s
      .toLowerCase()
      .replaceAll('á', 'a')
      .replaceAll('é', 'e')
      .replaceAll('í', 'i')
      .replaceAll('ó', 'o')
      .replaceAll('ú', 'u')
      .replaceAll('ü', 'u');

  @override
  Widget build(BuildContext context) {
    final lleno = widget.seleccionados.length >= widget.limite;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (widget.textoContador != null) ...[
          Text(
            widget.textoContador!,
            style: const TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: AppColors.inkMuted,
            ),
          ),
          const SizedBox(height: 6),
        ],
        if (widget.seleccionados.isNotEmpty) ...[
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final h in widget.seleccionados)
                InputChip(
                  label: Text(h.nombre),
                  onDeleted: () => widget.onToggle(h),
                  deleteIconColor: AppColors.orange,
                  backgroundColor: AppColors.yellowSoft,
                  labelStyle: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: AppColors.navy900,
                  ),
                  side: const BorderSide(color: AppColors.line),
                ),
            ],
          ),
          const SizedBox(height: 8),
        ],
        if (lleno)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: AppColors.cream,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              widget.mensajeLimite ??
                  'Ya elegiste ${widget.limite}. Quita una si quieres cambiarla.',
              style: const TextStyle(
                fontSize: 12.5,
                color: AppColors.inkMuted,
              ),
            ),
          )
        else
          RawAutocomplete<HabilidadPerfil>(
            textEditingController: _textCtrl,
            focusNode: _focus,
            optionsBuilder: (v) => _opciones(v.text),
            displayStringForOption: (h) => h.nombre,
            fieldViewBuilder: (context, textCtrl, focusNode, onSubmitted) {
              return TextField(
                controller: textCtrl,
                focusNode: focusNode,
                textInputAction: TextInputAction.none,
                style: const TextStyle(fontSize: 15, color: AppColors.navy900),
                decoration: InputDecoration(
                  hintText: 'Buscar habilidad',
                  hintStyle: const TextStyle(color: AppColors.inkMuted),
                  filled: true,
                  fillColor: AppColors.white,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 14,
                  ),
                  border: _borde(),
                  enabledBorder: _borde(),
                  focusedBorder: _borde(focused: true),
                  errorText: widget.error,
                ),
              );
            },
            optionsViewBuilder: (context, onSelected, options) {
              return Align(
                alignment: Alignment.topLeft,
                child: Material(
                  elevation: 6,
                  color: AppColors.white,
                  borderRadius: BorderRadius.circular(16),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      maxHeight: 260,
                      maxWidth: 420,
                    ),
                    child: options.isEmpty
                        ? const Padding(
                            padding: EdgeInsets.all(14),
                            child: Text(
                              'Sin coincidencias',
                              style: TextStyle(
                                color: AppColors.inkMuted,
                                fontSize: 14,
                              ),
                            ),
                          )
                        : ListView.builder(
                            shrinkWrap: true,
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            itemCount: options.length,
                            itemBuilder: (context, i) {
                              final h = options.elementAt(i);
                              return InkWell(
                                onTap: () => onSelected(h),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 16,
                                    vertical: 12,
                                  ),
                                  child: Text(
                                    h.nombre,
                                    style: const TextStyle(
                                      fontSize: 15,
                                      color: AppColors.navy900,
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                  ),
                ),
              );
            },
            onSelected: (h) {
              widget.onToggle(h);
              _textCtrl.clear();
            },
          ),
      ],
    );
  }

  static OutlineInputBorder _borde({bool focused = false}) =>
      OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(
          color: focused ? AppColors.orange : AppColors.line,
          width: focused ? 1.5 : 1,
        ),
      );
}
