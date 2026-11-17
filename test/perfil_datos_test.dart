import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:unimet_app/core/utils/perfil_errores.dart';
import 'package:unimet_app/core/utils/perfil_validadores.dart';
import 'package:unimet_app/models/perfil_estudiante.dart';

void main() {
  group('PerfilEstudiante.fromJson', () {
    test('tolera claves ausentes y null (el servidor puede no enviarlas)', () {
      final p = PerfilEstudiante.fromJson({'correo': 'a@b.com'});
      expect(p.correo, 'a@b.com');
      expect(p.nombre, isNull);
      expect(p.trimestre, isNull);
      expect(p.carrera, isNull);
      expect(p.habilidades, isEmpty);
      expect(p.progreso, 0);
      expect(p.verificado, isFalse);
      expect(p.carnetRegistrado, isFalse);
      expect(p.onboardingCompletado, isFalse);
      expect(p.universidad, 'Universidad Metropolitana');
    });

    test('parsea el JSON completo', () {
      final p = PerfilEstudiante.fromJson({
        'correo': 'luisa@correo.unimet.edu.ve',
        'nombre': 'Luisa',
        'telefono': '0412 1234567',
        'carrera': 'Ingeniería de Sistemas',
        'trimestre': 4,
        'ciudad': 'Caracas',
        'disponibilidad': '5_10',
        'bio': 'Estudiante de sistemas con ganas de aprender.',
        'portafolio_url': 'https://portafolio.example.com',
        'fecha_nacimiento': '2004-01-30',
        'edad': 22,
        'carnet_registrado': true,
        'verificado': true,
        'onboarding_completado': true,
        'progreso': 89,
        'habilidades': [
          {'id': 1, 'nombre': 'Excel'},
          {'id': 2, 'nombre': 'SQL'},
        ],
      });
      expect(p.trimestre, 4);
      expect(p.edad, 22);
      expect(p.fechaNacimiento, DateTime(2004, 1, 30));
      expect(p.habilidades.length, 2);
      expect(p.habilidades.first.id, 1);
      expect(p.etiquetaDisponibilidad, '5 a 10 horas por semana');
      expect(p.datosPendientes, isEmpty);
    });

    test('acepta trimestre y progreso como texto', () {
      final p = PerfilEstudiante.fromJson({
        'correo': 'x@y.z',
        'trimestre': '7',
        'progreso': '56',
      });
      expect(p.trimestre, 7);
      expect(p.progreso, 56);
    });
  });

  group('datosPendientes', () {
    test('lista los 9 datos que faltan', () {
      final p = PerfilEstudiante.fromJson({'correo': 'x@y.z'});
      expect(
        p.datosPendientes,
        containsAll([
          'nombre',
          'carrera',
          'trimestre',
          'ciudad',
          'teléfono',
          'habilidades',
          'disponibilidad',
          'descripción',
          'fecha de nacimiento',
        ]),
      );
      expect(p.datosPendientes.length, 9);
    });

    test('la bio corta no cuenta como completada', () {
      final p = PerfilEstudiante.fromJson({
        'correo': 'x@y.z',
        'bio': 'corta',
      });
      expect(p.datosPendientes, contains('descripción'));
      final q = p.copyWith(
        bio: 'Una descripción suficientemente larga para el progreso.',
      );
      expect(q.datosPendientes, isNot(contains('descripción')));
    });
  });

  group('Disponibilidad', () {
    test('códigos del servidor -> etiqueta', () {
      expect(Disponibilidad.desdeCodigo('menos_5')?.etiqueta,
          'Menos de 5 horas por semana');
      expect(Disponibilidad.desdeCodigo('5_10')?.etiqueta,
          '5 a 10 horas por semana');
      expect(Disponibilidad.desdeCodigo('10_20')?.etiqueta,
          '10 a 20 horas por semana');
      expect(Disponibilidad.desdeCodigo('mas_20')?.etiqueta,
          'Más de 20 horas por semana');
      expect(Disponibilidad.desdeCodigo('raro'), isNull);
      expect(Disponibilidad.desdeCodigo(null), isNull);
    });
  });

  group('Carrera', () {
    test('"Otra" es la opción centinela', () {
      expect(Carrera.otra.nombre, 'Otra');
      expect(Carrera.otra.esOtra, isTrue);
      expect(const Carrera(id: 1, nombre: 'Ingeniería Civil').esOtra, isFalse);
    });
  });

  group('traducirErrorPerfil', () {
    PostgrestException exc(String mensaje, {String? code}) =>
        PostgrestException(message: mensaje, code: code);

    test('cada código del servidor tiene su mensaje', () {
      expect(traducirErrorPerfil(exc('TELEFONO_INVALIDO')),
          contains('teléfono válido'));
      expect(traducirErrorPerfil(exc('TRIMESTRE_INVALIDO')),
          'El trimestre debe ser un número de 1 a 14.');
      expect(traducirErrorPerfil(exc('CARRERA_INVALIDA')),
          'Elige una carrera de la lista.');
      expect(traducirErrorPerfil(exc('CIUDAD_INVALIDA')), contains('ciudad'));
      expect(traducirErrorPerfil(exc('DISPONIBILIDAD_INVALIDA')),
          'Elige cuánto tiempo puedes dedicar.');
      expect(traducirErrorPerfil(exc('NOMBRE_BLOQUEADO')),
          'Tu nombre viene de tu carnet y no se puede cambiar.');
      expect(traducirErrorPerfil(exc('NOMBRE_INVALIDO')),
          'Escribe tu nombre completo.');
      expect(traducirErrorPerfil(exc('BIO_INVALIDA')), contains('300'));
      expect(traducirErrorPerfil(exc('PORTAFOLIO_INVALIDO')),
          contains('https://'));
      expect(traducirErrorPerfil(exc('FECHA_INVALIDA')),
          'Debes tener entre 16 y 27 años.');
      expect(traducirErrorPerfil(exc('SOLO_ESTUDIANTES')),
          'Inicia sesión como estudiante.');
      expect(traducirErrorPerfil(exc('NO_AUTENTICADO')),
          'Inicia sesión como estudiante.');
      expect(traducirErrorPerfil(exc('DATOS_INVALIDOS', code: '23514')),
          'Hay datos con formato inválido. Revísalos.');
      expect(traducirErrorPerfil(exc('ALGO_INESPERADO')),
          'No pudimos guardar. Intenta de nuevo.');
    });

    test('el límite de habilidades se ajusta al contexto', () {
      final e = exc('HABILIDADES_INVALIDAS');
      expect(traducirErrorPerfilConLimite(e, 10),
          'Elige entre 1 y 10 habilidades.');
      expect(
          traducirErrorPerfilConLimite(e, 5), 'Elige entre 1 y 5 habilidades.');
    });
  });

  group('PerfilValidadores', () {
    test('teléfono', () {
      expect(PerfilValidadores.telefono('0412 1234567'), isNull);
      expect(PerfilValidadores.telefono('+58 412-1234567'), isNull);
      expect(PerfilValidadores.telefono('123'), isNotNull);
      expect(PerfilValidadores.telefono('abcdefghij'), isNotNull);
      expect(PerfilValidadores.telefono(''), isNotNull);
    });

    test('trimestre solo 1 a 14', () {
      expect(PerfilValidadores.trimestre(1), isNull);
      expect(PerfilValidadores.trimestre(14), isNull);
      expect(PerfilValidadores.trimestre(0), isNotNull);
      expect(PerfilValidadores.trimestre(-1), isNotNull);
      expect(PerfilValidadores.trimestre(15), isNotNull);
      expect(PerfilValidadores.trimestre(null), isNotNull);
    });

    test('ciudad 2 a 60', () {
      expect(PerfilValidadores.ciudad('Caracas'), isNull);
      expect(PerfilValidadores.ciudad('A'), isNotNull);
      expect(PerfilValidadores.ciudad('x' * 61), isNotNull);
    });

    test('bio hasta 300', () {
      expect(PerfilValidadores.bio(''), isNull);
      expect(PerfilValidadores.bio('x' * 300), isNull);
      expect(PerfilValidadores.bio('x' * 301), isNotNull);
    });

    test('url https opcional', () {
      expect(PerfilValidadores.url('', nombreDelCampo: 'portafolio'), isNull);
      expect(PerfilValidadores.url(null, nombreDelCampo: 'portafolio'), isNull);
      expect(
          PerfilValidadores.url('https://x.dev', nombreDelCampo: 'p'), isNull);
      expect(PerfilValidadores.url('http://x.dev', nombreDelCampo: 'p'),
          isNotNull);
    });

    test('fecha no futura', () {
      expect(PerfilValidadores.fechaNacimiento(null), isNull);
      expect(PerfilValidadores.fechaNacimiento(DateTime(2000, 1, 1)), isNull);
      expect(
          PerfilValidadores.fechaNacimiento(
              DateTime.now().add(const Duration(days: 5))),
          isNotNull);
    });

    test('edad calculada', () {
      final hoy = DateTime.now();
      expect(PerfilValidadores.edadDe(DateTime(2000, 1, 1)), hoy.year - 2000);
      expect(PerfilValidadores.edadDe(null), isNull);
      // Todavía no ha cumplido años: resta uno.
      final sinCumple = DateTime(hoy.year - 20, hoy.month, hoy.day)
          .add(const Duration(days: 2));
      expect(PerfilValidadores.edadDe(sinCumple), 19);
    });

    test('nombre 3 a 100', () {
      expect(PerfilValidadores.nombre('Luisa'), isNull);
      expect(PerfilValidadores.nombre('Lu'), isNotNull);
      expect(PerfilValidadores.nombre('x' * 101), isNotNull);
    });

    test('sugerencias de ciudad', () {
      expect(PerfilValidadores.ciudadesSugeridas, contains('Caracas'));
      expect(PerfilValidadores.ciudadesSugeridas.length, 17);
    });
  });
}
