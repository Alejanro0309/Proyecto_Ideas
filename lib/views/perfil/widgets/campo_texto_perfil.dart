import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/theme/app_colors.dart';

/// Campo de texto del perfil con UNA sola decoración (sin envoltorios con
/// borde). Es el mismo componente para Teléfono, Ciudad y cualquier otro
/// campo: evita el defecto de "caja dentro de caja" que producía
/// `CajaCampoPerfil` + el `InputDecorationTheme` global.
class CampoTextoPerfil extends StatelessWidget {
  const CampoTextoPerfil({
    super.key,
    required this.controller,
    this.focusNode,
    this.hint,
    this.error,
    this.enabled = true,
    this.keyboardType,
    this.inputFormatters,
    this.textInputAction,
    this.textCapitalization = TextCapitalization.none,
    this.prefixText,
    this.suffixText,
    this.onChanged,
    this.onSubmitted,
    this.readOnly = false,
    this.onTap,
    this.maxLines = 1,
    this.minLines,
    this.maxLength,
  });

  final TextEditingController controller;
  final FocusNode? focusNode;
  final String? hint;
  final String? error;
  final bool enabled;
  final TextInputType? keyboardType;
  final List<TextInputFormatter>? inputFormatters;
  final TextInputAction? textInputAction;
  final TextCapitalization textCapitalization;
  final String? prefixText;
  final String? suffixText;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final bool readOnly;
  final VoidCallback? onTap;
  final int maxLines;
  final int? minLines;
  final int? maxLength;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      focusNode: focusNode,
      enabled: enabled,
      readOnly: readOnly,
      onTap: onTap,
      maxLines: maxLines,
      minLines: minLines,
      maxLength: maxLength,
      keyboardType: keyboardType,
      inputFormatters: inputFormatters,
      textInputAction: textInputAction,
      textCapitalization: textCapitalization,
      style: const TextStyle(fontSize: 15, color: AppColors.navy900),
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: const TextStyle(color: AppColors.inkMuted),
        errorText: error,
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
        prefixText: prefixText,
        suffixText: suffixText,
      ),
      onChanged: onChanged,
      onSubmitted: onSubmitted,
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
