import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Prohíbe `ScaffoldMessenger.showSnackBar` directo en las vistas.
///
/// El sistema de mensajes es UNO solo (`AppSnack`): así el color nunca depende
/// del tema ni de que alguien se olvide de clasificar el aviso. Si este test
/// falla, el mensaje se muestra por `AppSnack`.
void main() {
  test('ninguna vista llama a showSnackBar directamente', () {
    final raiz = Directory('lib');
    expect(raiz.existsSync(), isTrue, reason: 'Debe correrse desde el paquete');

    final infractores = <String>[];
    for (final entidad in raiz.listSync(recursive: true)) {
      if (entidad is! File || !entidad.path.endsWith('.dart')) continue;
      // El propio sistema de mensajes es el único que puede llamar a
      // ScaffoldMessenger.
      if (entidad.path.replaceAll('\\', '/').endsWith(
            'views/widgets/app_snack.dart',
          )) {
        continue;
      }
      final lineas = entidad.readAsLinesSync();
      for (var i = 0; i < lineas.length; i++) {
        final linea = lineas[i];
        if (linea.trimLeft().startsWith('//')) continue;
        if (linea.contains('showSnackBar')) {
          infractores.add('${entidad.path}:${i + 1}: ${linea.trim()}');
        }
      }
    }

    expect(
      infractores,
      isEmpty,
      reason: 'Usa AppSnack (lib/views/widgets/app_snack.dart) en vez de '
          'showSnackBar:\n${infractores.join('\n')}',
    );
  });
}
