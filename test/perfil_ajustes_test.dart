import 'package:flutter_test/flutter_test.dart';
import 'package:unimet_app/core/utils/perfil_validadores.dart';
import 'package:unimet_app/models/perfil_estudiante.dart';
import 'package:unimet_app/views/perfil/widgets/campo_carrera.dart';

/// Las 20 carreras que deja el SQL de ajustes, en el mismo orden.
List<Carrera> catalogo() => const [
      Carrera(
          id: 1, nombre: 'Ciencias Administrativas, mención Banca y Finanzas'),
      Carrera(id: 2, nombre: 'Ciencias Administrativas, mención Gerencia'),
      Carrera(id: 3, nombre: 'Comunicación Social y Empresarial'),
      Carrera(id: 4, nombre: 'Contaduría Pública'),
      Carrera(id: 5, nombre: 'Derecho'),
      Carrera(id: 6, nombre: 'Economía Empresarial'),
      Carrera(id: 7, nombre: 'Educación, mención Educación Inicial'),
      Carrera(id: 8, nombre: 'Educación, mención Educación Integral'),
      Carrera(id: 9, nombre: 'Educación, mención Gerencia'),
      Carrera(
        id: 10,
        nombre: 'Estudios Internacionales, mención Derecho Internacional',
      ),
      Carrera(id: 11, nombre: 'Estudios Liberales'),
      Carrera(id: 12, nombre: 'Idiomas Modernos'),
      Carrera(id: 13, nombre: 'Ingeniería Civil'),
      Carrera(id: 14, nombre: 'Ingeniería de Producción'),
      Carrera(id: 15, nombre: 'Ingeniería de Sistemas'),
      Carrera(id: 16, nombre: 'Ingeniería Eléctrica'),
      Carrera(id: 17, nombre: 'Ingeniería Mecánica'),
      Carrera(id: 18, nombre: 'Ingeniería Química'),
      Carrera(id: 19, nombre: 'Matemáticas Industriales'),
      Carrera(id: 20, nombre: 'Psicología'),
      Carrera.otra,
    ];

void main() {
  group('filtrarCarreras', () {
    test('sin búsqueda devuelve las 20 y "Otra" al final', () {
      final r = filtrarCarreras(catalogo(), '');
      expect(r.length, 21);
      expect(r.where((c) => !c.esOtra).length, 20);
      expect(r.last.esOtra, isTrue);
    });

    test('los 6 ejemplos del brief', () {
      expect(
        filtrarCarreras(catalogo(), 'sist').map((c) => c.nombre),
        ['Ingeniería de Sistemas'],
      );
      expect(
          filtrarCarreras(catalogo(), 'ing').where((c) => !c.esOtra).length, 6);
      expect(
        filtrarCarreras(catalogo(), 'educ').where((c) => !c.esOtra).length,
        3,
      );
      expect(
        filtrarCarreras(catalogo(), 'derecho').map((c) => c.nombre),
        containsAll([
          'Derecho',
          'Estudios Internacionales, mención Derecho Internacional'
        ]),
      );
      expect(
        filtrarCarreras(catalogo(), 'economia').map((c) => c.nombre),
        ['Economía Empresarial'],
      );
      expect(
        filtrarCarreras(catalogo(), 'admin').where((c) => !c.esOtra).length,
        2,
      );
      expect(filtrarCarreras(catalogo(), 'xyz'), isEmpty);
    });

    test('ignora mayúsculas y tildes', () {
      expect(
        filtrarCarreras(catalogo(), 'psicologia').map((c) => c.nombre),
        ['Psicología'],
      );
      expect(
        filtrarCarreras(catalogo(), 'PSICOLOGÍA').map((c) => c.nombre),
        ['Psicología'],
      );
      expect(
        filtrarCarreras(catalogo(), 'EDUCACION').where((c) => !c.esOtra).length,
        3,
      );
    });

    test('palabras en cualquier orden: todas deben aparecer', () {
      expect(
        filtrarCarreras(catalogo(), 'sistemas ingeniería').map((c) => c.nombre),
        ['Ingeniería de Sistemas'],
      );
      expect(
        filtrarCarreras(catalogo(), 'civil ingeniería').map((c) => c.nombre),
        ['Ingeniería Civil'],
      );
      // "banca" y "gerencia" están en dos carreras distintas: no debe devolver
      // una que no tenga las dos palabras.
      expect(filtrarCarreras(catalogo(), 'banca gerencia'), isEmpty);
    });

    test('"Otra" solo aparece si la búsqueda le corresponde', () {
      expect(
          filtrarCarreras(catalogo(), 'otra').map((c) => c.nombre), ['Otra']);
      expect(
        filtrarCarreras(catalogo(), 'xyz').where((c) => c.esOtra),
        isEmpty,
      );
    });
  });

  group('edadEn', () {
    final hoy = DateTime(2026, 11, 17);

    test('cumple 16 hoy -> 16 (válido)', () {
      final n = DateTime(2010, 11, 17);
      expect(PerfilValidadores.edadEn(n, hoy), 16);
      expect(PerfilValidadores.edadValida(n, hoy), isTrue);
    });

    test('a un día de cumplir 16 -> 15 (inválido)', () {
      final n = DateTime(2010, 11, 18);
      expect(PerfilValidadores.edadEn(n, hoy), 15);
      expect(PerfilValidadores.edadValida(n, hoy), isFalse);
    });

    test('a un día de cumplir 28 -> 27 (válido)', () {
      final n = DateTime(1998, 11, 18);
      expect(PerfilValidadores.edadEn(n, hoy), 27);
      expect(PerfilValidadores.edadValida(n, hoy), isTrue);
    });

    test('cumple 28 hoy -> 28 (inválido)', () {
      final n = DateTime(1998, 11, 17);
      expect(PerfilValidadores.edadEn(n, hoy), 28);
      expect(PerfilValidadores.edadValida(n, hoy), isFalse);
    });

    test('fecha futura -> negativo (inválido)', () {
      expect(
          PerfilValidadores.edadEn(hoy.add(const Duration(days: 1)), hoy), -1);
      expect(
        PerfilValidadores.edadEn(DateTime(2030, 1, 1), hoy),
        lessThan(0),
      );
    });

    test('29 de febrero', () {
      final biciesto = DateTime(2024, 2, 29);
      expect(PerfilValidadores.edadEn(DateTime(2004, 2, 29), biciesto), 20);
      // 28 de febrero de un año no bisiesto: aún no ha cumplido.
      expect(
          PerfilValidadores.edadEn(
              DateTime(2000, 2, 29), DateTime(2026, 2, 28)),
          25);
      // Al día siguiente sí.
      expect(
          PerfilValidadores.edadEn(DateTime(2000, 2, 29), DateTime(2026, 3, 1)),
          26);
    });

    test('31 de cualquier mes', () {
      final hoy31 = DateTime(2026, 1, 31);
      expect(
          PerfilValidadores.fechaLimiteSuperior(hoy31), DateTime(2010, 1, 31));
      expect(
          PerfilValidadores.fechaLimiteInferior(hoy31), DateTime(1998, 2, 1));
      expect(PerfilValidadores.fechaInicial(hoy31), DateTime(2006, 1, 31));
    });
  });

  group('límites del calendario', () {
    final hoy = DateTime(2026, 11, 17);

    test('lastDate = hoy - 16 años; firstDate = hoy - 28 años + 1 día', () {
      expect(
          PerfilValidadores.fechaLimiteSuperior(hoy), DateTime(2010, 11, 17));
      expect(
          PerfilValidadores.fechaLimiteInferior(hoy), DateTime(1998, 11, 18));
      expect(PerfilValidadores.fechaInicial(hoy), DateTime(2006, 11, 17));
    });

    test('initialDate queda dentro del rango', () {
      final inicial = PerfilValidadores.fechaInicial(hoy);
      expect(inicial.isBefore(PerfilValidadores.fechaLimiteInferior(hoy)),
          isFalse);
      expect(
          inicial.isAfter(PerfilValidadores.fechaLimiteSuperior(hoy)), isFalse);
    });

    test('29 de febrero: los límites no se salen del rango', () {
      final biciesto = DateTime(2024, 2, 29);
      expect(
        PerfilValidadores.fechaLimiteSuperior(biciesto),
        DateTime(2008, 2, 29),
      );
      expect(
        PerfilValidadores.fechaLimiteInferior(biciesto),
        DateTime(1996, 3, 1),
      );
      expect(
        PerfilValidadores.fechaInicial(biciesto),
        DateTime(2004, 2, 29),
      );
    });

    test('formatos de texto local', () {
      final f = DateTime(2004, 1, 5);
      expect(PerfilValidadores.fechaIso(f), '2004-01-05');
      expect(PerfilValidadores.fechaDDMMAAAA(f), '05/01/2004');
    });
  });
}
