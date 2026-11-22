import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Prohíbe que el formulario de autenticación valide en cada tecla.
///
/// Con `AutovalidateMode.onUserInteraction` el error "Mínimo 8 caracteres"
/// aparece y desaparece mientras se escribe: el `InputDecorator` agrega una
/// línea, la altura del campo cambia (la tarjeta está en un `AnimatedSize`) y,
/// si el ojo acaba de alternar `obscureText`, el campo deja de recibir teclas.
/// La validación es AL ENVIAR (`disabled`), con un helper FIJO que reserva el
/// espacio del error.
void main() {
  test('el formulario de autenticación no valida en cada tecla', () {
    final raices = ['lib/views/auth', 'lib/views/screens/auth'];
    final infractores = <String>[];
    for (final ruta in raices) {
      final dir = Directory(ruta);
      if (!dir.existsSync()) continue;
      for (final entidad in dir.listSync(recursive: true)) {
        if (entidad is! File || !entidad.path.endsWith('.dart')) continue;
        final lineas = entidad.readAsLinesSync();
        for (var i = 0; i < lineas.length; i++) {
          final linea = lineas[i];
          if (linea.trimLeft().startsWith('//')) continue;
          if (linea.contains('AutovalidateMode.onUserInteraction')) {
            infractores.add('${entidad.path}:${i + 1}: ${linea.trim()}');
          }
        }
      }
    }
    expect(
      infractores,
      isEmpty,
      reason: 'Usa AutovalidateMode.disabled y un helper fijo en los campos de '
          'contraseña:\n${infractores.join('\n')}',
    );
  });
}
