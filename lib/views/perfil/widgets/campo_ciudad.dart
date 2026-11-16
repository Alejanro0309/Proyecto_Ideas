import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/perfil_validadores.dart';

/// Campo de ciudad con autocompletado de sugerencias.
///
/// Acepta cualquier texto de 2 a 60 caracteres (las sugerencias son solo una
/// ayuda).
class CampoCiudad extends StatelessWidget {
  const CampoCiudad({
    super.key,
    required this.controller,
    this.error,
    this.enabled = true,
  });

  final TextEditingController controller;
  final String? error;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    return Autocomplete<String>(
      initialValue: TextEditingValue(text: controller.text),
      optionsBuilder: (valor) {
        final q = valor.text.trim().toLowerCase();
        if (q.isEmpty) return PerfilValidadores.ciudadesSugeridas;
        return PerfilValidadores.ciudadesSugeridas
            .where((c) => c.toLowerCase().contains(q))
            .toList(growable: false);
      },
      onSelected: (c) => controller.text = c,
      fieldViewBuilder: (context, textCtrl, focusNode, onSubmitted) {
        // Sincroniza el controlador externo con el del autocompletado.
        textCtrl.addListener(() {
          if (controller.text != textCtrl.text) controller.text = textCtrl.text;
        });
        return TextField(
          controller: textCtrl,
          focusNode: focusNode,
          enabled: enabled,
          textCapitalization: TextCapitalization.words,
          style: const TextStyle(fontSize: 15, color: AppColors.navy900),
          decoration: InputDecoration(
            hintText: 'Ej.: Caracas',
            hintStyle: const TextStyle(color: AppColors.inkMuted),
            filled: true,
            fillColor: enabled ? AppColors.white : AppColors.cream,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 14,
              vertical: 14,
            ),
            border: _borde(),
            enabledBorder: _borde(),
            focusedBorder: _borde(focused: true),
            disabledBorder: _borde(),
            errorText: error,
          ),
          onSubmitted: (_) => onSubmitted(),
        );
      },
    );
  }

  static OutlineInputBorder _borde({bool focused = false}) => OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(
          color: focused ? AppColors.orange : AppColors.line,
          width: focused ? 1.5 : 1,
        ),
      );
}
