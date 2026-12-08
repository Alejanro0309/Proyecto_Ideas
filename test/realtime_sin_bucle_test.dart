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

/// Extrae el contenido de una lista `const ... nombre = <T>[ ... ];`.
String _cuerpoLista(String codigo, String nombre) {
  final lineas = codigo.split('\n');
  var inicio = -1;
  for (var i = 0; i < lineas.length; i++) {
    if (lineas[i].contains(nombre) && lineas[i].contains('[')) {
      inicio = i;
      break;
    }
  }
  if (inicio < 0) fail('No se encontró la lista: $nombre');
  final cuerpo = <String>[];
  for (var i = inicio; i < lineas.length; i++) {
    cuerpo.add(lineas[i]);
    if (lineas[i].contains('];')) break;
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
      contains('const int kMaxReintentosRealtime = 7;'),
      reason: 'El tope debe existir y ser explícito.',
    );
  });

  test('los reintentos esperan cada vez más (1, 2, 4... hasta 60 s)', () {
    // La espera creciente es la regla que evita la ráfaga: reintentar de
    // inmediato colapsaba el hilo de UI.
    expect(codigo, contains('kEsperasReintentoRealtime'));
    expect(codigo, contains('Duration esperaReintentoRealtime'));

    final esperas = <int>[];
    // Solo dentro de la tabla kEsperasReintentoRealtime (el archivo tiene otras
    // esperas, como el sondeo de 45 s, que no deben contarse aquí).
    final tabla = _cuerpoLista(codigo, 'kEsperasReintentoRealtime');
    for (final linea in tabla.split('\n')) {
      final m = RegExp(r'Duration\(seconds:\s*(\d+)\)').firstMatch(linea);
      if (m != null) esperas.add(int.parse(m.group(1)!));
    }
    expect(esperas, isNotEmpty, reason: 'Debe haber una tabla de esperas.');
    // Estrictamente creciente y con techo de 60 s.
    for (var i = 1; i < esperas.length; i++) {
      expect(esperas[i], greaterThan(esperas[i - 1]),
          reason: 'Las esperas deben crecer: $esperas');
    }
    expect(esperas.last, 60, reason: 'El techo es 60 s.');
    expect(esperas.first, 1, reason: 'El primer reintento espera 1 s, no 0.');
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
