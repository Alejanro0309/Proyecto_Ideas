/// Validadores del perfil del estudiante (mismas reglas que el servidor).
///
/// Devuelven null si el valor es válido, o el mensaje de error en español.
class PerfilValidadores {
  const PerfilValidadores._();

  /// Teléfono: 7 a 20 caracteres (números, +, -, espacios y paréntesis).
  static final RegExp _telefono = RegExp(r'^\+?[0-9 ()-]{7,20}$');

  static const int trimestreMin = 1;
  static const int trimestreMax = 14;

  static const int ciudadMin = 2;
  static const int ciudadMax = 60;

  static const int bioMax = 300;
  static const int bioMinimoParaProgreso = 20;

  static const int nombreMin = 3;
  static const int nombreMax = 100;

  /// Sugerencias de ciudad del onboarding/perfil.
  static const List<String> ciudadesSugeridas = [
    'Caracas',
    'Valencia',
    'Maracay',
    'Barquisimeto',
    'Maracaibo',
    'Barcelona',
    'Puerto La Cruz',
    'Los Teques',
    'Guarenas',
    'Guatire',
    'San Antonio de los Altos',
    'Mérida',
    'San Cristóbal',
    'Ciudad Guayana',
    'Maturín',
    'Cumaná',
    'Porlamar',
  ];

  static String? telefono(String? valor) {
    final t = (valor ?? '').trim();
    if (t.isEmpty) return 'Escribe tu teléfono.';
    if (!_telefono.hasMatch(t)) {
      return 'Escribe un teléfono válido (7 a 20 caracteres: números, +, -, '
          'espacios).';
    }
    return null;
  }

  /// Acepta solo enteros entre 1 y 14.
  static String? trimestre(int? valor) {
    if (valor == null) return 'Elige tu trimestre.';
    if (valor < trimestreMin || valor > trimestreMax) {
      return 'El trimestre debe ser un número de $trimestreMin a '
          '$trimestreMax.';
    }
    return null;
  }

  static String? ciudad(String? valor) {
    final t = (valor ?? '').trim();
    if (t.isEmpty) return 'Escribe tu ciudad.';
    if (t.length < ciudadMin || t.length > ciudadMax) {
      return 'Escribe tu ciudad ($ciudadMin a $ciudadMax caracteres).';
    }
    return null;
  }

  static String? bio(String? valor) {
    final t = (valor ?? '').trim();
    if (t.length > bioMax) {
      return 'La descripción puede tener hasta $bioMax caracteres.';
    }
    return null;
  }

  /// Enlace https:// opcional (o vacío).
  static String? url(String? valor, {required String nombreDelCampo}) {
    final t = (valor ?? '').trim();
    if (t.isEmpty) return null;
    if (!RegExp(r'^https://[^\s]{4,190}$').hasMatch(t)) {
      return 'Escribe un enlace que empiece con https://';
    }
    return null;
  }

  /// Fecha de nacimiento opcional y no futura.
  static String? fechaNacimiento(DateTime? valor) {
    if (valor == null) return null;
    final hoy = DateTime.now();
    if (valor.isAfter(hoy)) {
      return 'La fecha de nacimiento no puede ser futura.';
    }
    if (valor.year < 1940) {
      return 'Escribe una fecha de nacimiento válida.';
    }
    return null;
  }

  static String? nombre(String? valor) {
    final t = (valor ?? '').trim();
    if (t.isEmpty) return 'Escribe tu nombre completo.';
    if (t.length < nombreMin || t.length > nombreMax) {
      return 'Escribe tu nombre completo ($nombreMin a $nombreMax caracteres).';
    }
    return null;
  }

  /// Edad a partir de la fecha (null si no hay fecha).
  static int? edadDe(DateTime? fecha) {
    if (fecha == null) return null;
    final hoy = DateTime.now();
    var edad = hoy.year - fecha.year;
    final cumpleEsteAno = hoy.month > fecha.month ||
        (hoy.month == fecha.month && hoy.day >= fecha.day);
    if (!cumpleEsteAno) edad--;
    return edad < 0 ? null : edad;
  }
}
