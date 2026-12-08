import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// El sello de compilación se imprime en la consola y NO en la interfaz.
///
/// Sin él, "solo pasa en Netlify" no se puede resolver: no hay manera de saber
/// qué código está corriendo en cada sitio. Con `--dart-define=BUILD_ID=...`
/// cada despliegue se identifica solo en la consola del navegador.
void main() {
  test('el sello se define por dart-define y se imprime una vez al arrancar',
      () {
    final sello = File('lib/core/build_info.dart').readAsStringSync();
    expect(sello, contains('String.fromEnvironment('));
    expect(sello, contains("'BUILD_ID'"));
    expect(sello, contains('buildIdTexto'));

    final main = File('lib/main.dart').readAsStringSync();
    expect(
      main,
      contains('debugPrint(buildIdTexto);'),
      reason: 'El sello debe imprimirse UNA vez, en main, al arrancar.',
    );
    // Solo una impresión: si alguien la duplica, el test lo delata.
    final impresiones =
        'debugPrint(buildIdTexto);'.allMatches(main).length;
    expect(impresiones, 1, reason: 'El sello se imprime una sola vez.');
  });

  test('el sello NO aparece en la interfaz', () {
    final infractores = <String>[];
    final raiz = Directory('lib/views');
    for (final entidad in raiz.listSync(recursive: true)) {
      if (entidad is! File || !entidad.path.endsWith('.dart')) continue;
      final contenido = entidad.readAsStringSync();
      if (contenido.contains('buildId') || contenido.contains('buildIdTexto')) {
        infractores.add(entidad.path);
      }
    }
    expect(
      infractores,
      isEmpty,
      reason: 'El sello es para la consola, no para la interfaz: '
          'solo sirve para identificar la compilación.\n'
          '${infractores.join('\n')}',
    );
  });
}
