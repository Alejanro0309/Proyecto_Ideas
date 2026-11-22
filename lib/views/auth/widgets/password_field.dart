import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Campo de contraseña con el "ojito" para mostrar/ocultar.
///
/// Fallo recurrente: al alternar `obscureText` el elemento de entrada se
/// reconstruye (en web cambia el `<input>` del DOM; en Android se reconfigura
/// la conexión de texto) y el campo se quedaba sin foco: no se podía seguir
/// escribiendo ni borrar.
///
/// Reglas:
/// - El `FocusNode` se crea en `initState` y se libera en `dispose`; el
///   controlador lo pasa el padre (nunca se crean en `build`).
/// - El ojito vive en un `ExcludeFocus`: al pulsarlo NO roba el foco.
/// - Al alternar se conservan texto y cursor y se devuelve el foco en el
///   siguiente frame (`addPostFrameCallback` + `requestFocus`) y se reintenta
///   a los 60 ms, porque el motor puede reconstruir el `<input>` después de ese
///   frame y soltar el foco otra vez.
/// - `enableSuggestions`/`autocorrect` desactivados y
///   `TextInputType.visiblePassword`.
/// - NO se limita la longitud con `inputFormatters`: un
///   `LengthLimitingTextInputFormatter` RECHAZA teclas (al escribir de más) y,
///   en Android, con el compositor del teclado (Gboard), deja el campo
///   desincronizado y pegado. La longitud máxima se valida al enviar
///   (`Validators.password`).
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
  });

  final TextEditingController controller;
  final String label;

  /// Nodo de foco del padre. Si no se pasa, el campo crea el suyo.
  final FocusNode? focusNode;

  final String? Function(String?)? validator;
  final TextInputAction? textInputAction;
  final ValueChanged<String>? onFieldSubmitted;
  final Iterable<String>? autofillHints;

  @override
  State<PasswordField> createState() => _PasswordFieldState();
}

class _PasswordFieldState extends State<PasswordField> {
  late final FocusNode _focusNode;
  late final bool _focusNodePropio;
  bool _obscure = true;

  /// Reintento de enfoque: el motor puede reconstruir el `<input>` después del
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

  void _alternar() {
    final teniaFoco = _focusNode.hasFocus;
    final seleccion = widget.controller.selection;

    setState(() => _obscure = !_obscure);
    if (!teniaFoco) return;

    void restaurar() {
      if (!mounted) return;
      if (!_focusNode.hasFocus) _focusNode.requestFocus();
      widget.controller.selection = seleccion;
    }

    // Al cambiar `obscureText` el input se reconstruye y pierde el foco y el
    // cursor. Se restauran en el siguiente frame…
    WidgetsBinding.instance.addPostFrameCallback((_) => restaurar());
    // …y se reintenta un poco después: el motor puede recrear el `<input>` tras
    // ese frame y volver a soltar el foco.
    _enfoqueTimer?.cancel();
    _enfoqueTimer = Timer(const Duration(milliseconds: 60), restaurar);
  }

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: widget.controller,
      focusNode: _focusNode,
      obscureText: _obscure,
      enableSuggestions: false,
      autocorrect: false,
      enableIMEPersonalizedLearning: false,
      keyboardType: TextInputType.visiblePassword,
      textInputAction: widget.textInputAction,
      autofillHints: widget.autofillHints,
      validator: widget.validator,
      onFieldSubmitted: widget.onFieldSubmitted,
      decoration: InputDecoration(
        labelText: widget.label,
        prefixIcon: const Icon(Icons.lock_outline),
        suffixIcon: Semantics(
          label: _obscure ? 'Mostrar contraseña' : 'Ocultar contraseña',
          button: true,
          child: ExcludeFocus(
            child: IconButton(
              icon: Icon(
                _obscure
                    ? Icons.visibility_outlined
                    : Icons.visibility_off_outlined,
              ),
              onPressed: _alternar,
            ),
          ),
        ),
      ),
    );
  }
}
