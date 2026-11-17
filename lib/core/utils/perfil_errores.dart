import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Traduce los errores del servidor (y de validación) a mensajes en español.
///
/// Las funciones de Supabase lanzan `RAISE EXCEPTION 'CODIGO'`; PostgREST los
/// devuelve como `PostgrestException` con ese texto en `message`.
String traducirErrorPerfil(Object error) {
  // En modo debug deja ver el error real completo.
  debugPrint('[perfil] error real: $error');

  final texto = error.toString().replaceAll('\n', ' ');

  bool es(String codigo) => texto.contains(codigo);

  if (error is PostgrestException) {
    if (es('TELEFONO_INVALIDO')) {
      return 'Escribe un teléfono válido (7 a 20 caracteres: números, +, -, '
          'espacios).';
    }
    if (es('TRIMESTRE_INVALIDO')) {
      return 'El trimestre debe ser un número de 1 a 14.';
    }
    if (es('CARRERA_INVALIDA')) return 'Elige una carrera de la lista.';
    if (es('CIUDAD_INVALIDA')) {
      return 'Escribe tu ciudad (2 a 60 caracteres).';
    }
    if (es('DISPONIBILIDAD_INVALIDA')) {
      return 'Elige cuánto tiempo puedes dedicar.';
    }
    if (es('HABILIDADES_INVALIDAS')) {
      return 'Elige entre 1 y 5 habilidades.';
    }
    if (es('NOMBRE_BLOQUEADO')) {
      return 'Tu nombre viene de tu carnet y no se puede cambiar.';
    }
    if (es('NOMBRE_INVALIDO')) return 'Escribe tu nombre completo.';
    if (es('BIO_INVALIDA')) {
      return 'La descripción puede tener hasta 300 caracteres.';
    }
    if (es('LINKEDIN_INVALIDO')) {
      return 'Escribe un enlace de LinkedIn que empiece con https://';
    }
    if (es('PORTAFOLIO_INVALIDO')) {
      return 'Escribe un enlace que empiece con https://';
    }
    if (es('FECHA_INVALIDA')) {
      return 'Escribe una fecha de nacimiento válida.';
    }
    if (es('SOLO_ESTUDIANTES') || es('NO_AUTENTICADO')) {
      return 'Inicia sesión como estudiante.';
    }
    // Violación de CHECK / CAST / fecha con mal formato.
    if (error.code == '23514' ||
        es('DATOS_INVALIDOS') ||
        es('invalid_text_representation') ||
        es('datetime_field_overflow')) {
      return 'Hay datos con formato inválido. Revísalos.';
    }
  }

  if (es('SOLO_ESTUDIANTES') || es('NO_AUTENTICADO')) {
    return 'Inicia sesión como estudiante.';
  }
  if (es('HABILIDADES_INVALIDAS')) return 'Elige entre 1 y 5 habilidades.';

  return 'No pudimos guardar. Intenta de nuevo.';
}

/// ¿El error es de "habilidad" para el límite del perfil (hasta 10)?
///
/// En el onboarding el servidor pide 1-5; en el perfil, hasta 10. Como el
/// servidor usa el mismo código, el caller ajusta el texto.
String traducirErrorPerfilConLimite(Object error, int limiteHabilidades) {
  final mensaje = traducirErrorPerfil(error);
  if (mensaje == 'Elige entre 1 y 5 habilidades.') {
    return 'Elige entre 1 y $limiteHabilidades habilidades.';
  }
  return mensaje;
}
