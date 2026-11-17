import 'package:flutter_test/flutter_test.dart';
import 'package:unimet_app/models/perfil_estudiante.dart';
import 'package:unimet_app/views/perfil/widgets/campo_carrera.dart';

/// Las 20 carreras que deja el SQL de ajustes, en el mismo orden.
List<Carrera> catalogo() => const [
      Carrera(id: 1, nombre: 'Ciencias Administrativas, mención Banca y Finanzas'),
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
      expect(filtrarCarreras(catalogo(), 'ing').where((c) => !c.esOtra).length, 6);
      expect(
        filtrarCarreras(catalogo(), 'educ').where((c) => !c.esOtra).length,
        3,
      );
      expect(
        filtrarCarreras(catalogo(), 'derecho').map((c) => c.nombre),
        containsAll(['Derecho', 'Estudios Internacionales, mención Derecho Internacional']),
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
      expect(filtrarCarreras(catalogo(), 'otra').map((c) => c.nombre), ['Otra']);
      expect(
        filtrarCarreras(catalogo(), 'xyz').where((c) => c.esOtra),
        isEmpty,
      );
    });
  });
}
