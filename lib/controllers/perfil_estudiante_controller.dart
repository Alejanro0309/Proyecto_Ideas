import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../controllers/providers.dart';
import '../models/perfil_estudiante.dart';

/// Perfil del estudiante autenticado, tal como lo devuelve
/// `mi_perfil_estudiante()`.
///
/// Atado al id del usuario: observa `currentUserProvider`, así que al cambiar de
/// cuenta (inicio, cierre o cambio de usuario) se recicla y nunca se muestran
/// los datos de otra persona. Es `autoDispose` y se puede invalidar con
/// `ref.invalidate(perfilEstudianteProvider)` después de guardar.
///
/// Devuelve null si no hay sesión o si la cuenta no es de estudiante
/// (`SOLO_ESTUDIANTES`): las empresas y el admin no usan este flujo.
final perfilEstudianteProvider =
    FutureProvider.autoDispose<PerfilEstudiante?>((ref) async {
  final user = ref.watch(currentUserProvider);
  if (user == null) return null;
  try {
    return await ref.watch(perfilRepositoryProvider).miPerfil();
  } on PostgrestException catch (e) {
    if (e.toString().contains('SOLO_ESTUDIANTES')) return null;
    rethrow;
  }
});

/// Catálogo de carreras (público) con "Otra" al final.
final carrerasProvider =
    FutureProvider.autoDispose<List<Carrera>>((ref) async {
  return ref.watch(perfilRepositoryProvider).carreras();
});

/// Catálogo de habilidades con su `id` numérico.
final habilidadesPerfilProvider =
    FutureProvider.autoDispose<List<HabilidadPerfil>>((ref) async {
  return ref.watch(perfilRepositoryProvider).habilidades();
});
