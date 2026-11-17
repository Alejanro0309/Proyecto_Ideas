import 'package:flutter/material.dart';

import '../../../core/utils/perfil_validadores.dart';
import 'campo_texto_perfil.dart';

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
        return CampoTextoPerfil(
          controller: textCtrl,
          focusNode: focusNode,
          enabled: enabled,
          hint: 'Ej.: Caracas',
          error: error,
          textCapitalization: TextCapitalization.words,
          onSubmitted: (_) => onSubmitted(),
        );
      },
    );
  }
}
