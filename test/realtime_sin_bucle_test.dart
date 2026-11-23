import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Extrae el cuerpo de una función por su firma (hasta el `}` que cierra el
/// bloque, contando llaves). Sirve para mirar DENTRO de una función sin
/// ejecutarla: no se puede simular Supabase Realtime en un test de widget.
String _cuerpo(String codigo, String firma) {
  final lineas = codigo.split('\n');
  var inicio = -1;
  for (var i = 0; i < lineas.length; i++) {
    if (lineas[i].contains(firma)) {
      inicio = i;
      break;
    }
  }
  if (inicio < 0) fail('No se encontró la firma: $firma');

  final cuerpo = <String>[];
  var llaves = 0;
  var abierto = false;
  for (var i = inicio; i < lineas.length; i++) {
    cuerpo.add(lineas[i]);
    llaves += lineas[i].split('{').length - 1;
    llaves -= lineas[i].split('}').length - 1;
    if (lineas[i].contains('{')) abierto = true;
    if (abierto && llaves <= 0) break;
  }
  return cuerpo.join('\n');
}

/// Prohíbe el reintento infinito de Realtime.
///
/// El build que publicaba Netlify tenía, en `RealtimeController`:
///
/// ```dart
/// void _alCambiarEstado(status, error) { ...; _activarSondeo(); }
/// void _activarSondeo() {
///   if (!_sondeando) { ...; return; }
///   _reintentarCanales();          // <-- reentrada inmediata
/// }
/// void _reintentarCanales() { ...; _abrirCanales(userId); }
/// ```
///
/// Si la suscripción falla, la cadena subscribe error -> _alCambiarEstado ->
/// _activarSondeo -> _reintentarCanales -> _abrirCanales -> subscribe error
/// corría SIN ESPERAR NADA entre intentos y con `_canales.clear()` + 4
/// `removeChannel` por vuelta: el hilo de UI se colapsaba y Chrome mostraba
/// "Esperar o Salir de la página". Solo pasaba en release (en debug el
/// `assert` del ciclo lo delataba antes) y solo con estudiantes, porque son
/// los que reciben el error de suscripción.
void main() {
  final ruta = 'lib/core/realtime/realtime_sync.dart';
  final codigo = File(ruta).readAsStringSync();

  test('el controlador tiene tope de reintentos', () {
    expect(
      codigo,
      contains('if (_reintentosSeguidos >= kMaxReintentosRealtime)'),
      reason: 'Sin tope, un canal que error reintenta para siempre.',
    );
    expect(
      codigo,
      contains('const int kMaxReintentosRealtime = 3;'),
      reason: 'El tope debe existir y ser explícito.',
    );
  });

  test('el sondeo NO reentraba en su propio reintento', () {
    final cuerpo = _cuerpo(codigo, 'void _activarSondeo()');
    expect(
      cuerpo,
      contains('if (_sondeando) return;'),
      reason: 'Si ya se está sondeando, no se puede volver a intentar aquí: '
          'ese era el bucle inmediato que colgaba el hilo de UI.',
    );
    expect(
      cuerpo,
      isNot(contains('_reintentarCanales();')),
      reason: '_activarSondeo no debe reintentar canales por su cuenta: '
          'los reintentos los hace SOLO el temporizador.',
    );
  });

  test('el callback de error no reabre canales', () {
    final cuerpo = _cuerpo(codigo, 'void _alCambiarEstado(');
    expect(
      cuerpo,
      isNot(contains('_abrirCanales')),
      reason: 'El callback de error no debe reabrir canales: reentrar en su '
          'propio reintento produce recursión infinita.',
    );
  });

  test('los reintentos los hace solo el temporizador y con tope', () {
    final cuerpo = _cuerpo(codigo, 'void _reintentarCanales()');
    expect(
      cuerpo,
      contains('kMaxReintentosRealtime'),
      reason: 'El reintento debe respetar el tope.',
    );
  });
}
