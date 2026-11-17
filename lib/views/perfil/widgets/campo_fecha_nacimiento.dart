import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/perfil_validadores.dart';
import 'campo_texto_perfil.dart';

/// Campo "Fecha de nacimiento": al tocarlo abre el calendario en español y
/// permite escribir la fecha en el modo de entrada del propio calendario.
///
/// Rango permitido: 16 a 27 años (calculado con [hoy], o con la fecha actual).
/// Se muestra como dd/MM/aaaa y debajo aparece "Edad: N años".
class CampoFechaNacimiento extends StatefulWidget {
  const CampoFechaNacimiento({
    super.key,
    required this.valor,
    required this.onChanged,
    this.error,
    this.hoy,
  });

  final DateTime? valor;
  final ValueChanged<DateTime?> onChanged;
  final String? error;

  /// Fecha de referencia para los límites y la edad (solo para pruebas).
  final DateTime? hoy;

  @override
  State<CampoFechaNacimiento> createState() => _CampoFechaNacimientoState();
}

class _CampoFechaNacimientoState extends State<CampoFechaNacimiento> {
  late final TextEditingController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = TextEditingController(text: _texto(widget.valor));
  }

  @override
  void didUpdateWidget(covariant CampoFechaNacimiento oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.valor != oldWidget.valor) {
      _ctrl.text = _texto(widget.valor);
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  static String _texto(DateTime? v) =>
      v == null ? '' : PerfilValidadores.fechaDDMMAAAA(v);

  DateTime get _hoy => widget.hoy ?? DateTime.now();

  Future<void> _abrirCalendario() async {
    final ahora = _hoy;
    final primera = PerfilValidadores.fechaLimiteInferior(ahora);
    final ultima = PerfilValidadores.fechaLimiteSuperior(ahora);
    var inicial = widget.valor ?? PerfilValidadores.fechaInicial(ahora);
    if (inicial.isBefore(primera) || inicial.isAfter(ultima)) {
      inicial = PerfilValidadores.fechaInicial(ahora);
    }
    final seleccion = await showDatePicker(
      context: context,
      initialDate: inicial,
      firstDate: primera,
      lastDate: ultima,
      initialEntryMode: DatePickerEntryMode.calendar,
      helpText: 'Fecha de nacimiento',
      cancelText: 'Cancelar',
      confirmText: 'Aceptar',
      errorFormatText: 'Escribe una fecha válida',
      errorInvalidText: 'Debes tener entre 16 y 27 años.',
      fieldHintText: 'dd/MM/aaaa',
      locale: const Locale('es'),
    );
    if (seleccion != null) widget.onChanged(seleccion);
  }

  @override
  Widget build(BuildContext context) {
    final edad = widget.valor == null
        ? null
        : PerfilValidadores.edadEn(widget.valor!, _hoy);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        CampoTextoPerfil(
          controller: _ctrl,
          readOnly: true,
          onTap: _abrirCalendario,
          hint: 'dd/MM/aaaa',
          error: widget.error,
        ),
        if (edad != null)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              'Edad: $edad años',
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: AppColors.inkMuted,
              ),
            ),
          ),
      ],
    );
  }
}
