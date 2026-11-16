import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';

/// Lista desplegable del perfil, igual que `SelectField` del filtro de
/// "Explorar retos" (PopupMenuButton, sin `DropdownMenu`, que falla con el
/// `inputDecorationTheme` en Flutter 3.47) pero con valor opcional: cuando no
/// se ha elegido nada muestra un hint en gris.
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

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        LayoutBuilder(builder: (context, c) {
          final w = c.maxWidth;
          final elegido = valor;
          return Semantics(
            label: hint,
            button: true,
            child: PopupMenuButton<T>(
              tooltip: '',
              position: PopupMenuPosition.under,
              offset: const Offset(0, 8),
              color: Colors.white,
              elevation: 6,
              constraints: BoxConstraints(minWidth: w, maxWidth: w),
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
                        const Icon(Icons.check, size: 18, color: AppColors.orange),
                    ]),
                  ),
              ],
              child: Container(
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
                      elegido == null ? hint : labelOf(elegido),
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 15,
                        color: elegido == null
                            ? AppColors.inkMuted
                            : AppColors.navy900,
                      ),
                    ),
                  ),
                  const Icon(Icons.unfold_more, size: 20),
                ]),
              ),
            ),
          );
        }),
      ],
    );
  }
}
