import 'package:flutter/material.dart';

import '../../auth/widgets/password_field.dart';

/// Pantalla de pruebas SOLO para encontrar el fallo del campo de contraseña.
///
/// Existe ÚNICAMENTE si se compila con `--dart-define=PRUEBAS=true`: no entra
/// en la compilación normal ni en la que se publica.
///
/// Siete variantes, cada una con su tarjeta y sus números en vivo (longitud,
/// foco, teclas), para decidir con datos cuál NO se bloquea.
///
/// Secuencia que debe hacer quien prueba en cada variante:
///   escribir 12 caracteres -> pulsar el ojo -> borrar hasta 0 (cruzando el 8)
///   -> repetir 5 veces.

/// Estado compartido de una variante: controlador, foco y contadores.
class _EstadoVariante {
  _EstadoVariante(this.controlador, this.focusNode);

  final TextEditingController controlador;
  final FocusNode focusNode;
  int teclas = 0;
}

class _TarjetaVariante extends StatefulWidget {
  const _TarjetaVariante({
    required this.codigo,
    required this.titulo,
    required this.descripcion,
    required this.construir,
  });

  final String codigo;
  final String titulo;
  final String descripcion;
  final Widget Function(_EstadoVariante estado) construir;

  @override
  State<_TarjetaVariante> createState() => _TarjetaVarianteState();
}

class _TarjetaVarianteState extends State<_TarjetaVariante> {
  late final _EstadoVariante _estado;

  @override
  void initState() {
    super.initState();
    _estado = _EstadoVariante(TextEditingController(), FocusNode());
    _estado.controlador.addListener(_alCambiar);
    _estado.focusNode.addListener(_alCambiar);
  }

  @override
  void dispose() {
    _estado.controlador.removeListener(_alCambiar);
    _estado.focusNode.removeListener(_alCambiar);
    _estado.controlador.dispose();
    _estado.focusNode.dispose();
    super.dispose();
  }

  void _alCambiar() {
    if (!mounted) return;
    setState(() => _estado.teclas++);
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      key: ValueKey('tarjeta-${widget.codigo}'),
      margin: const EdgeInsets.only(bottom: 16),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('${widget.codigo}. ${widget.titulo}',
                style: const TextStyle(
                    fontWeight: FontWeight.w800, fontSize: 16)),
            const SizedBox(height: 4),
            Text(widget.descripcion,
                style: const TextStyle(fontSize: 12, color: Colors.black54)),
            const SizedBox(height: 12),
            widget.construir(_estado),
            const SizedBox(height: 10),
            Builder(builder: (context) {
              return Text(
                'longitud: ${_estado.controlador.text.length} · '
                'foco: ${_estado.focusNode.hasFocus ? 'sí' : 'no'} · '
                'teclas: ${_estado.teclas}',
                style: const TextStyle(fontSize: 12),
              );
            }),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Campos de cada variante
// ─────────────────────────────────────────────────────────────────────────────

/// V1: el campo actual, tal como está hoy (`PasswordField`).
Widget _campoV1(_EstadoVariante e) => PasswordField(
      key: const ValueKey('campo-v1'),
      controller: e.controlador,
      label: 'Contraseña',
      validator: _validar8,
    );

/// V2: sin errorText dinámico. Línea de ayuda gris FIJA que reserva el espacio;
/// la validación solo se muestra al enviar (aquí nunca se envía).
Widget _campoV2(_EstadoVariante e) => TextFormField(
      key: const ValueKey('campo-v2'),
      controller: e.controlador,
      focusNode: e.focusNode,
      obscureText: true,
      enableSuggestions: false,
      autocorrect: false,
      decoration: const InputDecoration(
        labelText: 'Contraseña',
        helperText: 'Mínimo 8 caracteres',
      ),
    );

/// V3: campo "pelado": sin formateadores de longitud, sin maxLength, sin
/// autofill, sin anuncios de accesibilidad.
Widget _campoV3(_EstadoVariante e) => _OjoSimple(
      key: const ValueKey('campo-v3'),
      estado: e,
      pelado: true,
    );

/// V4: el ojo FUERA del campo, como interruptor.
Widget _campoV4(_EstadoVariante e) {
  return Column(
    key: const ValueKey('campo-v4'),
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      _CampoObscuro(
        controlador: e.controlador,
        focusNode: e.focusNode,
        mostrar: ValueNotifier<bool>(false),
      ),
    ],
  );
}

/// V5: el ojo dentro, sin tomar el foco; devuelve foco y cursor en el siguiente
/// frame.
Widget _campoV5(_EstadoVariante e) => _OjoSimple(
      key: const ValueKey('campo-v5'),
      estado: e,
      restaurar: true,
    );

/// V6: dos campos (uno oculto y uno visible) que comparten el controlador con
/// una Key estable.
Widget _campoV6(_EstadoVariante e) => _DosCamposCompartidos(estado: e);

/// V7: sin ojo (control): siempre oculto.
Widget _campoV7(_EstadoVariante e) => _CampoObscuro(
      key: const ValueKey('campo-v7'),
      controlador: e.controlador,
      focusNode: e.focusNode,
      mostrar: ValueNotifier<bool>(true),
    );

String? _validar8(String? v) =>
    (v == null || v.length < 8) ? 'Mínimo 8 caracteres' : null;

// ─────────────────────────────────────────────────────────────────────────────
// Implementaciones
// ─────────────────────────────────────────────────────────────────────────────

/// Campo con el ojo dentro. [restaurar] devuelve foco y cursor tras alternar.
class _OjoSimple extends StatefulWidget {
  const _OjoSimple({
    super.key,
    required this.estado,
    this.pelado = false,
    this.restaurar = false,
  });

  final _EstadoVariante estado;
  final bool pelado;
  final bool restaurar;

  @override
  State<_OjoSimple> createState() => _OjoSimpleState();
}

class _OjoSimpleState extends State<_OjoSimple> {
  bool _obscure = true;

  @override
  void dispose() {
    super.dispose();
  }

  void _alternar() {
    final teniaFoco = widget.estado.focusNode.hasFocus;
    final texto = widget.estado.controlador.text;
    setState(() => _obscure = !_obscure);
    if (!widget.restaurar || !teniaFoco) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (widget.estado.controlador.text != texto) return;
      if (!widget.estado.focusNode.hasFocus) {
        widget.estado.focusNode.requestFocus();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      key: widget.key,
      controller: widget.estado.controlador,
      focusNode: widget.estado.focusNode,
      obscureText: _obscure,
      enableSuggestions: !widget.pelado ? false : false,
      autocorrect: false,
      autofillHints: widget.pelado ? null : const <String>[],
      decoration: InputDecoration(
        labelText: 'Contraseña',
        helperText: 'Mínimo 8 caracteres',
        suffixIcon: widget.pelado
            ? null
            : ExcludeFocus(
                child: IconButton(
                  tooltip: 'Mostrar contraseña',
                  icon: Icon(_obscure
                      ? Icons.visibility_outlined
                      : Icons.visibility_off_outlined),
                  onPressed: _alternar,
                ),
              ),
      ),
    );
  }
}

/// Campo cuyo "mostrar" lo controla un interruptor de fuera (V4) o fijo (V7).
class _CampoObscuro extends StatefulWidget {
  const _CampoObscuro({
    super.key,
    required this.controlador,
    required this.focusNode,
    required this.mostrar,
  });

  final TextEditingController controlador;
  final FocusNode focusNode;
  final ValueNotifier<bool> mostrar;

  @override
  State<_CampoObscuro> createState() => _CampoObscuroState();
}

class _CampoObscuroState extends State<_CampoObscuro> {
  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: widget.mostrar,
      builder: (context, mostrar, _) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextFormField(
            key: widget.key == null ? null : ValueKey('${widget.key}-input'),
            controller: widget.controlador,
            focusNode: widget.focusNode,
            obscureText: !mostrar,
            decoration: const InputDecoration(
              labelText: 'Contraseña',
              helperText: 'Mínimo 8 caracteres',
            ),
          ),
          if (widget.key != null && '${widget.key}' == 'campo-v4')
            TextButton.icon(
              key: const ValueKey('boton-ojo-v4'),
              onPressed: () => widget.mostrar.value = !mostrar,
              icon: Icon(mostrar
                  ? Icons.visibility_off_outlined
                  : Icons.visibility_outlined),
              label: Text(mostrar ? 'Ocultar contraseña' : 'Mostrar contraseña'),
            ),
        ],
      ),
    );
  }
}

/// V6: dos campos que comparten el controlador con una Key estable.
class _DosCamposCompartidos extends StatefulWidget {
  const _DosCamposCompartidos({required this.estado});

  final _EstadoVariante estado;

  @override
  State<_DosCamposCompartidos> createState() => _DosCamposCompartidosState();
}

class _DosCamposCompartidosState extends State<_DosCamposCompartidos> {
  @override
  Widget build(BuildContext context) {
    return Column(
      key: const ValueKey('campo-v6'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextFormField(
          key: const ValueKey('v6-oculto'),
          controller: widget.estado.controlador,
          focusNode: widget.estado.focusNode,
          obscureText: true,
          decoration: const InputDecoration(labelText: 'Oculto'),
        ),
        const SizedBox(height: 10),
        TextFormField(
          key: const ValueKey('v6-visible'),
          controller: widget.estado.controlador,
          focusNode: widget.estado.focusNode,
          obscureText: false,
          decoration: const InputDecoration(labelText: 'Visible'),
        ),
      ],
    );
  }
}

/// La pantalla.
class PruebaContrasenaScreen extends StatelessWidget {
  const PruebaContrasenaScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Pruebas: contraseña')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: const [
            _Aviso(),
            _TarjetaVariante(
              codigo: 'V1',
              titulo: 'Campo actual',
              descripcion:
                  'El PasswordField de hoy, con el ojo dentro y la línea de ayuda '
                  'fija.',
              construir: _campoV1,
            ),
            _TarjetaVariante(
              codigo: 'V2',
              titulo: 'Sin errorText dinámico',
              descripcion:
                  'Ayuda gris fija que reserva su espacio; sin errores en el medio '
                  'del tecleo.',
              construir: _campoV2,
            ),
            _TarjetaVariante(
              codigo: 'V3',
              titulo: 'Campo pelado',
              descripcion:
                  'Sin formateadores de longitud, sin maxLength, sin autofill y sin '
                  'anuncios de accesibilidad.',
              construir: _campoV3,
            ),
            _TarjetaVariante(
              codigo: 'V4',
              titulo: 'Ojo fuera del campo',
              descripcion:
                  'Un interruptor debajo alterna la visibilidad; el campo nunca '
                  'reconstruye su entrada.',
              construir: _campoV4,
            ),
            _TarjetaVariante(
              codigo: 'V5',
              titulo: 'Ojo dentro + restaurar foco',
              descripcion:
                  'El ojo no roba el foco; se devuelve foco y cursor en el '
                  'siguiente frame.',
              construir: _campoV5,
            ),
            _TarjetaVariante(
              codigo: 'V6',
              titulo: 'Dos campos con controlador compartido',
              descripcion:
                  'Uno oculto y uno visible comparten controlador, con Key '
                  'estable.',
              construir: _campoV6,
            ),
            _TarjetaVariante(
              codigo: 'V7',
              titulo: 'Sin ojo (control)',
              descripcion: 'Siempre oculto, sin botón que alterne.',
              construir: _campoV7,
            ),
          ],
        ),
      ),
    );
  }
}

class _Aviso extends StatelessWidget {
  const _Aviso();

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF7ED),
        borderRadius: BorderRadius.circular(12),
      ),
      child: const Text(
        'En cada variante: escribe 12 caracteres, pulsa el ojo y borra hasta 0 '
        '(cruzando los 8). Repite 5 veces. Apunta cuál se bloquea.',
        style: TextStyle(fontSize: 13),
      ),
    );
  }
}
