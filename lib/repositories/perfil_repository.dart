import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/perfil_estudiante.dart';

/// Repositorio del perfil del estudiante: funciones del servidor + tablas de
/// lectura pública (`carreras`, `habilidades`).
class PerfilRepository {
  PerfilRepository(this._client);

  final SupabaseClient _client;

  /// `mi_perfil_estudiante()`: todo el perfil en un JSON.
  ///
  /// Lanza `PostgrestException` con `SOLO_ESTUDIANTES` si la cuenta no es de
  /// estudiante (el caller decide si eso es null o un error).
  Future<PerfilEstudiante> miPerfil() async {
    final data = await _client.rpc('mi_perfil_estudiante');
    if (data is! Map) {
      throw StateError('La función mi_perfil_estudiante no devolvió un objeto');
    }
    return PerfilEstudiante.fromJson(Map<String, dynamic>.from(data));
  }

  /// Carreras del catálogo (solo activas: la política ya filtra) + "Otra".
  Future<List<Carrera>> carreras() async {
    final data =
        await _client.from('carreras').select('id, nombre').order('orden');
    final lista = [
      for (final fila in (data as List))
        Carrera.fromJson(Map<String, dynamic>.from(fila as Map)),
    ];
    lista.add(Carrera.otra);
    return lista;
  }

  /// Catálogo de habilidades con su `id` numérico.
  Future<List<HabilidadPerfil>> habilidades() async {
    final data =
        await _client.from('habilidades').select('id, nombre').order('nombre');
    return [
      for (final fila in (data as List))
        HabilidadPerfil.fromJson(Map<String, dynamic>.from(fila as Map)),
    ];
  }

  /// Guarda la página "Completa tu perfil" (las 7 preguntas del onboarding).
  ///
  /// La fecha se envía como texto local "yyyy-MM-dd" (sin hora ni UTC: no se
  /// corre un día en zonas horarias).
  Future<void> guardarOnboarding({
    required String telefono,
    required DateTime fechaNacimiento,
    required int trimestre,
    required String carrera,
    required String ciudad,
    required List<int> habilidadesIds,
    required String disponibilidad,
  }) async {
    await _client.rpc('guardar_onboarding', params: {
      'p_telefono': telefono,
      'p_fecha_nacimiento':
          '${fechaNacimiento.year.toString().padLeft(4, '0')}-'
              '${fechaNacimiento.month.toString().padLeft(2, '0')}-'
              '${fechaNacimiento.day.toString().padLeft(2, '0')}',
      'p_trimestre': trimestre,
      'p_carrera': carrera,
      'p_ciudad': ciudad,
      'p_habilidades': habilidadesIds,
      'p_disponibilidad': disponibilidad,
    });
  }

  /// Edita el perfil. `cambios` debe contener SOLO los campos que cambiaron.
  Future<void> actualizarPerfil(Map<String, dynamic> cambios) async {
    await _client.rpc('actualizar_mi_perfil', params: {'p_datos': cambios});
  }
}
