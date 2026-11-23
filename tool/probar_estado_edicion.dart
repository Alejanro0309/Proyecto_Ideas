import 'dart:io';

import 'package:supabase/supabase.dart';

/// Verifica contra Supabase que existan y se comporten las funciones de la
/// Parte A (edición de retos):
///
///   1. estado_edicion_reto
///   2. guardar_reto (debe devolver CAMPOS_BLOQUEADOS si se intenta cambiar el
///      título de un reto ya publicado)
///   3. eliminar_reto
///
/// Corre con: dart run tool/probar_estado_edicion.dart
/// No escribe nada: solo lee y, como mucho, intenta un guardado que debe
/// rechazar el servidor.
Future<void> main() async {
  final envFile = File('.env');
  final valores = <String, String>{};
  if (envFile.existsSync()) {
    for (final linea in envFile.readAsLinesSync()) {
      final t = linea.trim();
      if (t.isEmpty || t.startsWith('#')) continue;
      final i = t.indexOf('=');
      if (i <= 0) continue;
      valores[t.substring(0, i).trim()] = t.substring(i + 1).trim();
    }
  }

  final url = valores['SUPABASE_URL'] ?? '';
  final key = valores['SUPABASE_ANON_KEY'] ?? '';
  final supa = SupabaseClient(url, key);

  const correo = 'comercialandina@gmail.com';
  const pass = 'comercialandina12345';

  print('== login ==');
  final session = await supa.auth.signInWithPassword(email: correo, password: pass);
  final uid = session.user?.id;
  print('uid: $uid');

  print('\n== mis_retos_empresa ==');
  final retos = await supa.rpc('mis_retos_empresa') as List;
  print('cantidad: ${retos.length}');
  Map<String, dynamic>? candidato;
  for (final r in retos.take(8)) {
    final m = Map<String, dynamic>.from(r as Map);
    final id = '${m['reto_id'] ?? m['id']}';
    print('  - id=$id titulo="${m['titulo']}" '
        'estado=${m['estado_visible'] ?? m['estado']} '
        'cupos=${m['cupos']} seleccionados=${m['seleccionados']}');
  }
  if (retos.isEmpty) {
    print('No hay retos: no se pueden probar el resto de funciones.');
    exit(0);
  }

  // Un reto publicado o en curso: el que tiene sentido para probar bloqueos.
  for (final r in retos) {
    final m = Map<String, dynamic>.from(r as Map);
    final est = '${m['estado_visible'] ?? m['estado']}';
    if (est == 'publicado' || est == 'en_curso' || est == 'publicada') {
      candidato = m;
      break;
    }
  }
  candidato ??= Map<String, dynamic>.from(retos.first as Map);
  final retoId = '${candidato['reto_id'] ?? candidato['id']}';
  print('\nreto usado: id=$retoId '
      'estado=${candidato['estado_visible'] ?? candidato['estado']}');

  // 1. estado_edicion_reto
  print('\n== 1. estado_edicion_reto ==');
  try {
    final data = await supa
        .rpc('estado_edicion_reto', params: {'p_reto_id': retoId});
    print('OK -> ${data is Map ? data : data}');
  } catch (e) {
    print('FALTA o FALLÓ -> $e');
  }

  // 2. guardar_reto intentando cambiar el título de un reto publicado
  print('\n== 2. guardar_reto cambiando el titulo ==');
  try {
    final datos = <String, dynamic>{
      'titulo': 'Titulo que no deberia aceptarse',
      'descripcion': 'Cambio de prueba',
    };
    final data =
        await supa.rpc('guardar_reto', params: {
      'p_reto_id': retoId,
      'p_datos': datos,
    });
    print('DEVOLVIÓ (esperado CAMPOS_BLOQUEADOS) -> $data');
  } catch (e) {
    print('ERROR -> $e');
  }

  // 2b. guardar_reto sin cambiar el título (solo descripcion): debe funcionar.
  print('\n== 2b. guardar_reto solo descripcion ==');
  try {
    final datos = <String, dynamic>{'descripcion': 'Descripcion de prueba'};
    final data =
        await supa.rpc('guardar_reto', params: {
      'p_reto_id': retoId,
      'p_datos': datos,
    });
    print('OK -> $data');
  } catch (e) {
    print('ERROR -> $e');
  }

  // 3. eliminar_reto con un id que no existe
  print('\n== 3. eliminar_reto (id inexistente) ==');
  try {
    final data = await supa.rpc('eliminar_reto',
        params: {'p_reto_id': '00000000-0000-0000-0000-000000000000'});
    print('DEVOLVIÓ -> $data');
  } catch (e) {
    print('ERROR (controlado) -> $e');
  }
}
