/// Validadores del perfil del estudiante (mismas reglas que el servidor).
///
/// Devuelven null si el valor es válido, o el mensaje de error en español.
class PerfilValidadores {
  const PerfilValidadores._();

  /// Teléfono: 7 a 20 caracteres (números, +, -, espacios y paréntesis).
  static final RegExp _telefono = RegExp(r'^\+?[0-9 ()-]{7,20}$');

  static const int trimestreMin = 1;
  static const int trimestreMax = 14;

  static const int edadMin = 16;
  static const int edadMax = 27;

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

  /// Edad exacta en años cumplidos a [hoy].
  ///
  /// Si [nacimiento] es posterior a [hoy] devuelve un número negativo (fecha
  /// futura). Se construyen fechas sin hora para que la comparación sea por
  /// día, no por instante.
  static int edadEn(DateTime nacimiento, DateTime hoy) {
    final n = DateTime(nacimiento.year, nacimiento.month, nacimiento.day);
    final h = DateTime(hoy.year, hoy.month, hoy.day);
    if (n.isAfter(h)) return -1;
    var edad = h.year - n.year;
    final cumpleEsteAno =
        h.month > n.month || (h.month == n.month && h.day >= n.day);
    if (!cumpleEsteAno) edad--;
    return edad;
  }

  /// ¿La fecha de nacimiento deja una edad de 16 a 27 años?
  static bool edadValida(DateTime nacimiento, DateTime hoy) {
    final edad = edadEn(nacimiento, hoy);
    return edad >= edadMin && edad <= edadMax;
  }

  /// Último día permitido: hoy menos 16 años (ya cumplió 16).
  static DateTime fechaLimiteSuperior(DateTime hoy) =>
      _restarAnos(_hoySinHora(hoy), 16);

  /// Primer día permitido: hoy menos 28 años, más 1 día (todavía no cumple 28).
  static DateTime fechaLimiteInferior(DateTime hoy) =>
      _restarAnos(_hoySinHora(hoy), 28).add(const Duration(days: 1));

  /// Fecha inicial del calendario: hace 20 años, dentro del rango permitido.
  static DateTime fechaInicial(DateTime hoy) {
    final primera = fechaLimiteInferior(hoy);
    final ultima = fechaLimiteSuperior(hoy);
    final candidata = _restarAnos(_hoySinHora(hoy), 20);
    if (candidata.isBefore(primera)) return primera;
    if (candidata.isAfter(ultima)) return ultima;
    return candidata;
  }

  static DateTime _hoySinHora(DateTime h) => DateTime(h.year, h.month, h.day);

  /// Resta [anos] a [fecha] cuidando el 29 de febrero y los fines de mes.
  static DateTime _restarAnos(DateTime fecha, int anos) {
    final anio = fecha.year - anos;
    final dia = _diaValido(anio, fecha.month, fecha.day);
    return DateTime(anio, fecha.month, dia);
  }

  static int _diaValido(int anio, int mes, int dia) {
    final ultimoDia = DateTime(anio, mes + 1, 0).day;
    return dia > ultimoDia ? ultimoDia : dia;
  }

  /// Texto local "yyyy-MM-dd" (sin hora y sin UTC: no se corre un día).
  static String fechaIso(DateTime f) => '${f.year.toString().padLeft(4, '0')}-'
      '${f.month.toString().padLeft(2, '0')}-'
      '${f.day.toString().padLeft(2, '0')}';

  /// Texto local "dd/MM/aaaa".
  static String fechaDDMMAAAA(DateTime f) =>
      '${f.day.toString().padLeft(2, '0')}/'
      '${f.month.toString().padLeft(2, '0')}/'
      '${f.year.toString().padLeft(4, '0')}';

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

  /// Fecha de nacimiento opcional. Si existe, debe dejar una edad de 16 a 27.
  static String? fechaNacimiento(DateTime? valor) {
    if (valor == null) return null;
    if (!edadValida(valor, DateTime.now())) {
      return 'Debes tener entre 16 y 27 años.';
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
    return edadEn(fecha, DateTime.now());
  }
}
