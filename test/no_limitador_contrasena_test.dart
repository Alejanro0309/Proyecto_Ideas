import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Prohíbe limitar la ENTRADA de los campos de contraseña.
///
/// Un `LengthLimitingTextInputFormatter` (o `maxLength` en la decoración)
/// RECHAZA teclas: al escribir de más, el navegador/teclado ya aceptó la tecla
/// y Flutter la descarta, y en Android —con el compositor de Gboard— el campo
/// queda desincronizado y "pegado" (no se puede borrar). La longitud máxima se
/// valida al enviar (`Validators.password`).
void main() {
  test('ningún campo de contraseña limita la entrada', () {
    final raiz = Directory('lib');
    expect(raiz.existsSync(), isTrue, reason: 'Debe correrse desde el paquete');

    final infractores = <String>[];
    for (final entidad in raiz.listSync(recursive: true)) {
      if (entidad is! File || !entidad.path.endsWith('.dart')) continue;
      final lineas = entidad.readAsLinesSync();
      for (var i = 0; i < lineas.length; i++) {
        final linea = lineas[i];
        if (linea.trimLeft().startsWith('//')) continue;
        if (linea.contains('LengthLimitingTextInputFormatter')) {
          infractores.add('${entidad.path}:${i + 1}: ${linea.trim()}');
        }
      }
    }

    expect(
      infractores,
      isEmpty,
      reason: 'No limites la entrada de contraseñas con formatters: valida al '
          'enviar con Validators.password:\n${infractores.join('\n')}',
    );
  });
}
