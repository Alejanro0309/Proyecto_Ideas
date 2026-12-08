import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Campo de contraseña con el "ojito" para mostrar/ocultar.
///
/// Fallo recurrente ("el teclado se queda pegado" al pulsar el ojito):
/// `EditableText` reconfigura la conexión de texto cuando cambia `obscureText`
/// (flutter/lib/src/widgets/editable_text.dart, `didUpdateWidget` ->
/// `TextInputConnection.updateConfig`). En Android eso cambia el tipo de
/// entrada y el IME se reinicia; si el teclado tenía una región de composición
/// abierta (Gboard), el campo deja de responder: no escribe y no borra.
///
/// Por eso:
/// - Antes de alternar se limpia la región de composición.
/// - El `FocusNode` se crea en `initState` y se libera en `dispose`; el
///   controlador lo pasa el padre (nunca se crean en `build`).
/// - El ojito vive en un `ExcludeFocus`: al pulsarlo NO roba el foco.
/// - Al alternar se conserva texto y cursor y se devuelve el foco en el
///   siguiente frame y a los 60 ms. Si el usuario ya escribió o borró, NO se
///   toca su selección (antes un temporizador tardío la pisaba y dejaba el
///   cursor fuera de rango, lo que también traba la entrada).
///   NO se cambia la `key` del campo: recrear el elemento hace que el foco se
///   pierda tras varios toques seguidos (comprobado en el navegador).
/// - `enableSuggestions`/`autocorrect`/`enableIMEPersonalizedLearning` en
///   falso y `TextInputType.visiblePassword`.
/// - NO se limita la longitud con `inputFormatters`: limitar la entrada
///   rechaza teclas y la desincroniza con el teclado. La longitud máxima se
///   valida al enviar (`Validators.password`).
class PasswordField extends StatefulWidget {
  const PasswordField({
      super.key,
      required this.controller,
      required this.label,
      this.focusNode,
      this.validator,
      this.textInputAction,
      this.onFieldSubmitted,
      this.autofillHints,
      this.helperText = 'Mínimo 8 caracteres',
      this.errorText,
    });

  @override
  State<PasswordField> createState() => _PasswordFieldState();

  final TextEditingController controller;
  final String label;

  /// Nodo de foco del padre. Si no se pasa, el campo crea el suyo.
  final FocusNode? focusNode;

  final String? Function(String?)? validator;
  final TextInputAction? textInputAction;
  final ValueChanged<String>? onFieldSubmitted;
  final Iterable<String>? autofillHints;

  /// Ayuda FIJA debajo del campo. Ocupa el mismo lugar que el error, así que
  /// la altura NUNCA cambia cuando la validación pasa de válida a inválida
  /// (antes el error aparecía en pleno tecleo, cambiaba la altura y el campo se
  /// bloqueaba al estar enfocado y con el ojo alternado).
  final String? helperText;

    /// Mensaje de error fijo en rojo, en la línea reservada debajo del campo.
    final String? errorText;
}

class _PasswordFieldState extends State<PasswordField> {
  late final FocusNode _focusNode;
  late final bool _focusNodePropio;
  bool _showPreview = false;

  /// Reintento de enfoque: el motor puede reconstruir la entrada después del
  /// primer frame.
  Timer? _enfoqueTimer;

  @override
  void initState() {
    super.initState();
    final externo = widget.focusNode;
    if (externo != null) {
      _focusNode = externo;
      _focusNodePropio = false;
    } else {
      _focusNode = FocusNode();
      _focusNodePropio = true;
    }
  }

  @override
  void dispose() {
    _enfoqueTimer?.cancel();
    if (_focusNodePropio) _focusNode.dispose();
    super.dispose();
  }

  /// Acota la selección al tamaño actual del texto: una selección fuera de
  /// rango deja la entrada rota (y en Android traba el IME).
  TextSelection _acotar(TextSelection s) {
    final len = widget.controller.text.length;
    if (s.baseOffset <= len && s.extentOffset <= len) return s;
    return TextSelection(
      baseOffset: s.baseOffset.clamp(0, len),
      extentOffset: s.extentOffset.clamp(0, len),
    );
  }

  void _alternar() {
    final teniaFoco = _focusNode.hasFocus;
    final texto = widget.controller.text;
    final seleccion = _acotar(widget.controller.selection);

    // 1) Limpiar la composición pendiente: si el teclado estaba componiendo
    //    (Gboard), el cambio de tipo de entrada la pierde y el campo se queda
    //    "pegado".
    if (widget.controller.value.composing != TextRange.empty) {
      widget.controller.value = TextEditingValue(
        text: texto,
        selection: seleccion,
        composing: TextRange.empty,
      );
    }

    // 2) Cambiar estado de la vista previa.
    setState(() => _showPreview = !_showPreview);
    if (!teniaFoco) return;

    // 3) Devolver el foco y el cursor. Solo si el texto sigue igual: si el
    //    usuario ya escribió o borró, no se toca su selección.
    //    NO se quita el foco antes de alternar (probado: deja una ventana de
    //    ~90 ms sin foco en la que se pierden teclas y los tests de foco
    //    fallan).
    void restaurar() {
      if (!mounted) return;
      if (widget.controller.text != texto) return;
      if (!_focusNode.hasFocus) _focusNode.requestFocus();
      widget.controller.selection = _acotar(seleccion);
    }

    WidgetsBinding.instance.addPostFrameCallback((_) => restaurar());
    _enfoqueTimer?.cancel();
    _enfoqueTimer = Timer(const Duration(milliseconds: 60), restaurar);
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextFormField(
          controller: widget.controller,
          focusNode: _focusNode,
          obscureText: true,
          enableSuggestions: false,
          autocorrect: false,
          enableIMEPersonalizedLearning: false,
          keyboardType: TextInputType.visiblePassword,
          textInputAction: widget.textInputAction,
          autofillHints: null,
          validator: widget.validator,
          onFieldSubmitted: widget.onFieldSubmitted,
          decoration: InputDecoration(
            labelText: widget.label,
            prefixIcon: const Icon(Icons.lock_outline),
            suffixIcon: Semantics(
              label: _showPreview ? 'Ocultar contraseña' : 'Mostrar contraseña',
              button: true,
              child: ExcludeFocus(
                child: IconButton(
                  icon: Icon(
                    _showPreview
                        ? Icons.visibility_off_outlined
                        : Icons.visibility_outlined,
                  ),
                  onPressed: _alternar,
                ),
              ),
            ),
          ),
        ),
        if (_showPreview)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4.0),
            child: Text(
              widget.controller.text.isNotEmpty
                  ? widget.controller.text
                  : 'Solo tu puedes ver esto',
              style: TextStyle(color: Colors.grey[600], fontSize: 12),
            ),
          ),
        // Línea reservada para el mensaje de error o el texto de ayuda.
        SizedBox(
          height: 24,
          child: widget.errorText != null
              ? Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4.0),
                  child: Text(
                    widget.errorText!,
                    style: const TextStyle(color: Colors.red, fontSize: 12),
                  ),
                )
              : Text(
                  widget.helperText ?? '',
                  style: TextStyle(color: Colors.grey[600], fontSize: 12),
                ),
        ),
      ],
    );
  }
}
