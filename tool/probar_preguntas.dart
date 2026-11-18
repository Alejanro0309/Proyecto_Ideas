import 'dart:io';

import 'package:supabase/supabase.dart';

/// Prueba E2E real de las preguntas de retos:
/// sugeridas, guardar_reto con 3 tipos, preguntas_reto_empresa (con clave),
/// detalle sin clave, obtener_reto sin clave, postularse y candidatos_reto.
///
/// Corre con: dart run tool/probar_preguntas.dart
const url = 'https://pimtcenhfihzbcovirof.supabase.co';
const key = 'sb_publishable_9bNqdEgjjupm1Y7ts1_tVA_UjNUDFVk';

const empresaCorreo = 'comercialandina@gmail.com';
const empresaPass = 'comercialandina12345';
const estudianteCorreo = 'carlos@correo.unimet.edu.ve';
const estudiantePass = 'carlos12345';
const estudiante2Correo = 'maria@correo.unimet.edu.ve';
const estudiante2Pass = 'maria12345';

int fallos = 0;
void check(bool ok, String msg) {
  print('  ${ok ? 'OK  ' : 'FALLO'} - $msg');
  if (!ok) fallos++;
}

Future<void> main() async {
  final s = SupabaseClient(url, key);
  String? retoId;

  try {
    // 1. La empresa lee el banco de sugeridas.
    print('== 1. preguntas_sugeridas (empresa) ==');
    await s.auth
        .signInWithPassword(email: empresaCorreo, password: empresaPass);
    final sup = await s.from('preguntas_sugeridas').select(
        'id, tipo, enunciado, opciones, correcta, categoria, area_slug, orden');
    final lista = (sup as List).cast<Map<String, dynamic>>();
    check(lista.length == 18,
        'el banco trae 18 sugeridas (trajo ${lista.length})');
    final tipos = lista.map((e) => e['tipo']).toSet();
    check(
        tipos
            .containsAll(['seleccion_simple', 'verdadero_falso', 'desarrollo']),
        'hay de los 3 tipos: $tipos');
    final conClave = lista.where((e) => e['correcta'] != null).length;
    check(conClave > 0, 'algunas traen respuesta correcta ($conClave)');
    final datos = lista.where((e) => e['area_slug'] == 'datos').toList();
    check(datos.length == 2, '2 sugeridas de Datos (trajo ${datos.length})');

    // 2. Crea un reto publicado con una pregunta de cada tipo.
    print('\n== 2. guardar_reto (publicar) ==');
    final datosReto = <String, dynamic>{
      'titulo': 'Reto E2E de preguntas',
      'descripcion': 'Reto creado por tool/probar_preguntas.dart',
      'area_slug': 'datos',
      'habilidades': <String>[],
      'duracion_dias': 3,
      'presupuesto_usd': 100,
      'fecha_limite': DateTime.now()
          .add(const Duration(days: 14))
          .toIso8601String()
          .split('T')
          .first,
      'cupos': 2,
      'entregables': ['Entregable E2E'],
      'publicar': true,
      'preguntas': [
        {
          'tipo': 'seleccion_simple',
          'enunciado': '¿Qué lenguaje se usa para dar estilo a una página web?',
          'opciones': ['HTML', 'CSS', 'SQL', 'Python'],
          'correcta': 'CSS',
        },
        {
          'tipo': 'verdadero_falso',
          'enunciado':
              'Un diseño responsive se adapta al tamaño de la pantalla.',
          'correcta': 'Verdadero',
        },
        {
          'tipo': 'desarrollo',
          'enunciado': 'En pocas palabras, ¿cómo abordarías este reto?',
        },
      ],
    };
    try {
      final res = await s.rpc('guardar_reto',
          params: {'p_reto_id': null, 'p_datos': datosReto});
      retoId = res as String?;
      check(retoId != null, 'reto creado: $retoId');
    } catch (e) {
      check(false, 'guardar_reto falló: $e');
    }

    if (retoId != null) {
      // 3. La empresa ve la clave al editar.
      print('\n== 3. preguntas_reto_empresa (trae la clave) ==');
      final pqe =
          await s.rpc('preguntas_reto_empresa', params: {'p_reto_id': retoId});
      final pqs = (pqe as List).cast<Map<String, dynamic>>();
      check(pqs.length == 3, '3 preguntas (trajo ${pqs.length})');
      check(pqs[0]['tipo'] == 'seleccion_simple', 'la 1 es selección simple');
      check(pqs[1]['tipo'] == 'verdadero_falso', 'la 2 es verdadero o falso');
      check(pqs[2]['tipo'] == 'desarrollo', 'la 3 es desarrollo');
      check(pqs[0]['correcta'] == 'CSS', 'la 1 tiene correcta CSS');
      check(pqs[1]['correcta'] == 'Verdadero', 'la 2 tiene correcta Verdadero');
      check(pqs[2]['correcta'] == null, 'la 3 no tiene correcta');

      // 4. El detalle normal NO trae la clave.
      print('\n== 4. detalle_reto_empresa (sin clave) ==');
      final det =
          await s.rpc('detalle_reto_empresa', params: {'p_reto_id': retoId});
      final detalle = (det as Map).cast<String, dynamic>();
      final detPreguntas = ((detalle['preguntas'] as List?) ?? const [])
          .cast<Map<String, dynamic>>();
      check(detPreguntas.every((p) => p.containsKey('correcta') == false),
          'el detalle no incluye "correcta"');

      // 5. El estudiante ve las preguntas sin la clave.
      print('\n== 5. obtener_reto (estudiante, sin clave) ==');
      await s.auth.signOut();
      await s.auth.signInWithPassword(
          email: estudianteCorreo, password: estudiantePass);
      final obt = await s.rpc('obtener_reto', params: {'p_reto_id': retoId});
      final obtLista = (obt as List).cast<Map<String, dynamic>>();
      final obtDetalle = obtLista.first;
      final obtPreguntas = ((obtDetalle['preguntas'] as List?) ?? const [])
          .cast<Map<String, dynamic>>();
      check(obtPreguntas.length == 3, 'el estudiante ve 3 preguntas');
      check(obtPreguntas.every((p) => p['correcta'] == null),
          'ninguna trae la respuesta correcta');
      check(obtPreguntas[0]['opciones'] != null, 'la 1 trae opciones');

      // 6. Postulación correcta (2 de 2).
      print('\n== 6. postularse (carlos, correctas) ==');
      final r1 = await s.rpc('postularse', params: {
        'p_reto_id': retoId,
        'p_respuestas': [
          {'orden': 1, 'respuesta': 'CSS'},
          {'orden': 2, 'respuesta': 'Verdadero'},
          {'orden': 3, 'respuesta': 'Haría un plan y probaría con el usuario.'},
        ],
      });
      check(r1 != null, 'postulación de carlos: $r1');

      // 7. Segundo estudiante con una incorrecta (1 de 2).
      print('\n== 7. postularse (maria, una incorrecta) ==');
      await s.auth.signOut();
      await s.auth.signInWithPassword(
          email: estudiante2Correo, password: estudiante2Pass);
      final r2 = await s.rpc('postularse', params: {
        'p_reto_id': retoId,
        'p_respuestas': [
          {'orden': 1, 'respuesta': 'HTML'},
          {'orden': 2, 'respuesta': 'Verdadero'},
          {'orden': 3, 'respuesta': 'Investigaría y luego propondría.'},
        ],
      });
      check(r2 != null, 'postulación de maria: $r2');

      // 8. La empresa revisa candidatos con ✓/✗.
      print('\n== 8. candidatos_reto (empresa) ==');
      await s.auth.signOut();
      await s.auth
          .signInWithPassword(email: empresaCorreo, password: empresaPass);
      final cand =
          await s.rpc('candidatos_reto', params: {'p_reto_id': retoId});
      final candidatos = (cand as List).cast<Map<String, dynamic>>();
      check(
          candidatos.length == 2, '2 candidatos (trajo ${candidatos.length})');
      for (final c in candidatos) {
        final resps = ((c['respuestas'] as List?) ?? const [])
            .cast<Map<String, dynamic>>();
        print('     ${c['estudiante_nombre']}: '
            'conClave=${c['preguntas_con_clave']} aciertos=${c['aciertos']} '
            'tipos=${resps.map((r) => r['tipo']).toList()} '
            'aciertosResp=${resps.map((r) => r['acierto']).toList()}');
      }
      final carlos = candidatos.firstWhere(
          (c) => c['estudiante_nombre'] == 'Carlos',
          orElse: () => const {});
      final maria = candidatos.firstWhere(
          (c) => c['estudiante_nombre'] == 'Maria',
          orElse: () => const {});
      check(carlos.isNotEmpty && carlos['preguntas_con_clave'] == 2,
          'carlos: 2 preguntas con clave');
      check(carlos.isNotEmpty && carlos['aciertos'] == 2, 'carlos: 2 aciertos');
      check(maria.isNotEmpty && maria['aciertos'] == 1, 'maria: 1 acierto');
      final carlosResp = ((carlos['respuestas'] as List?) ?? const [])
          .cast<Map<String, dynamic>>();
      check(carlosResp.isNotEmpty && carlosResp[0]['acierto'] == true,
          'carlos: respuesta 1 acierto=true');
      check(carlosResp.length > 2 && carlosResp[2]['acierto'] == null,
          'carlos: la de desarrollo no tiene acierto');
    }
  } catch (e, st) {
    print('EXCEPCIÓN: $e\n$st');
    fallos++;
  } finally {
    // Limpieza: retiran los estudiantes y la empresa borra el reto.
    print('\n== limpieza ==');
    try {
      if (retoId != null) {
        await s.auth.signOut();
        await s.auth.signInWithPassword(
            email: estudianteCorreo, password: estudiantePass);
        try {
          await s.rpc('retirar_postulacion', params: {'p_reto_id': retoId});
        } catch (e) {
          print('  carlos no tenía postulación: $e');
        }
        await s.auth.signOut();
        await s.auth.signInWithPassword(
            email: estudiante2Correo, password: estudiante2Pass);
        try {
          await s.rpc('retirar_postulacion', params: {'p_reto_id': retoId});
        } catch (e) {
          print('  maria no tenía postulación: $e');
        }
        await s.auth.signOut();
        await s.auth
            .signInWithPassword(email: empresaCorreo, password: empresaPass);
        await s.rpc('eliminar_reto', params: {'p_reto_id': retoId});
        print('  reto E2E eliminado');
      }
    } catch (e) {
      print('  no se pudo limpiar: $e');
    }
    await s.auth.signOut();
  }

  print('\n${fallos == 0 ? "TODO OK" : "FALLOS: $fallos"}');
  exit(fallos == 0 ? 0 : 1);
}
