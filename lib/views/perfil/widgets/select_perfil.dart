import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';

/// Lista desplegable del perfil, igual que `SelectField` del filtro de
/// "Explorar retos" (sin `DropdownMenu`, que falla con el
/// `inputDecorationTheme` en Flutter 3.47) pero con valor opcional: cuando no
/// se ha elegido nada muestra un hint en gris.
///
/// En móvil abre una hoja inferior desplazable (la lista completa cabe en
/// 360x640); en escritorio ancla un menú BAJO el campo, con altura máxima de
/// 300 px y scroll.
class SelectPerfil<T> extends StatelessWidget {
  const SelectPerfil({
    super.key,
    required this.valor,
    required this.opciones,
    required this.labelOf,
    required this.onChanged,
    required this.hint,
    this.error,
  });

  final T? valor;
  final List<T> opciones;
  final String Function(T) labelOf;
  final ValueChanged<T> onChanged;
  final String hint;
  final String? error;

  /// Altura máxima del menú en escritorio.
  static const double alturaMaximaMenu = 300;

  @override
  Widget build(BuildContext context) {
    final esMovil = MediaQuery.sizeOf(context).width < 600;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        LayoutBuilder(builder: (context, c) {
          final w = c.maxWidth;
          final elegido = valor;
          final campo = _Campo(
            hint: hint,
            etiqueta: elegido == null ? null : labelOf(elegido),
            error: error,
          );
          return Semantics(
            label: hint,
            button: true,
            child: esMovil
                ? InkWell(
                    onTap: () => _abrirHoja(context),
                    borderRadius: BorderRadius.circular(16),
                    child: campo,
                  )
                : PopupMenuButton<T>(
                    tooltip: '',
                    position: PopupMenuPosition.under,
                    offset: const Offset(0, 8),
                    color: Colors.white,
                    elevation: 6,
                    constraints: BoxConstraints(
                      minWidth: w,
                      maxWidth: w,
                      maxHeight: alturaMaximaMenu,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                    onSelected: onChanged,
                    itemBuilder: (_) => [
                      for (final o in opciones)
                        PopupMenuItem<T>(
                          value: o,
                          height: 48,
                          child: Row(children: [
                            Expanded(
                              child: Text(
                                labelOf(o),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            if (o == elegido)
                              const Icon(
                                Icons.check,
                                size: 18,
                                color: AppColors.orange,
                              ),
                          ]),
                        ),
                    ],
                    child: campo,
                  ),
          );
        }),
      ],
    );
  }

  Future<void> _abrirHoja(BuildContext context) async {
    final altura = MediaQuery.sizeOf(context).height * 0.85;
    final seleccion = await showModalBottomSheet<T>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: altura),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 10),
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppColors.line,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Text(
                  hint,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: AppColors.navy900,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Flexible(
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: opciones.length,
                  itemBuilder: (ctx, i) {
                    final o = opciones[i];
                    final seleccionado = o == valor;
                    return ListTile(
                      title: Text(
                        labelOf(o),
                        style: const TextStyle(
                          fontSize: 15,
                          color: AppColors.navy900,
                        ),
                      ),
                      trailing: seleccionado
                          ? const Icon(
                              Icons.check,
                              size: 20,
                              color: AppColors.orange,
                            )
                          : null,
                      onTap: () => Navigator.pop(ctx, o),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
    if (seleccion != null) onChanged(seleccion);
  }
}

/// Caja blanca del selector (la misma en móvil y escritorio).
class _Campo extends StatelessWidget {
  const _Campo({required this.hint, this.etiqueta, this.error});

  final String hint;
  final String? etiqueta;
  final String? error;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 56,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: error != null ? AppColors.error : AppColors.line,
        ),
      ),
      child: Row(children: [
        Expanded(
          child: Text(
            etiqueta ?? hint,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 15,
              color: etiqueta == null ? AppColors.inkMuted : AppColors.navy900,
            ),
          ),
        ),
        const Icon(Icons.unfold_more, size: 20),
      ]),
    );
  }
}
