import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/reto_empresa.dart';
import '../repositories/retos_repository.dart';
import 'providers.dart';

/// Estado del formulario de crear/editar reto.
class RetoFormState {
  const RetoFormState({
    this.isLoading = true,
    this.isSaving = false,
    this.errorMessage,
    this.codigoError,
    this.modoBloqueado = false,
    this.estadoEdicion,
  });
  final bool isLoading;
  final bool isSaving;
  final String? errorMessage;

  /// Código del ÚLTIMO error del servidor (CUPOS_INVALIDOS, FECHA_INVALIDA...).
  /// Sirve para mostrar el mensaje junto al campo que lo causó.
  final String? codigoError;
  final bool modoBloqueado;

  /// Bloqueos y permisos según el servidor (`estado_edicion_reto`).
  final EstadoEdicionReto? estadoEdicion;

  RetoFormState copyWith({
    bool? isLoading,
    bool? isSaving,
    String? errorMessage,
    String? codigoError,
    bool? modoBloqueado,
    EstadoEdicionReto? estadoEdicion,
    bool limpiarError = false,
    bool limpiarEstado = false,
  }) =>
      RetoFormState(
        isLoading: isLoading ?? this.isLoading,
        isSaving: isSaving ?? this.isSaving,
        errorMessage: limpiarError ? null : (errorMessage ?? this.errorMessage),
        codigoError:
            limpiarError ? null : (codigoError ?? this.codigoError),
        modoBloqueado: modoBloqueado ?? this.modoBloqueado,
        estadoEdicion: limpiarEstado
            ? null
            : (estadoEdicion ?? this.estadoEdicion),
      );
}

class RetoFormController extends StateNotifier<RetoFormState> {
  /// NO se carga aquí: crear el controlador también ocurre mientras el árbol
  /// construye, y Riverpod prohíbe modificar un provider en ese momento
  /// ("Tried to modify a provider while the widget tree was building"), que es
  /// lo que dejaba el formulario de edición vacío. Quien carga es la pantalla,
  /// después del primer frame.
  RetoFormController(this._repo, this._retoId)
      : super(RetoFormState(isLoading: _retoId != null));

  final RetosRepository _repo;
  final String? _retoId;

  Future<RetoEditable?> cargar() async {
    state = state.copyWith(isLoading: true, limpiarError: true);
    try {
      final reto = await _repo.detalleRetoEmpresa(_retoId!);
      if (reto == null) {
        state = state.copyWith(isLoading: false);
        return null;
      }
      // El detalle no trae la respuesta correcta; esta función sí (solo el
      // dueño del reto la ve).
      final preguntas = await _repo.preguntasRetoEmpresa(_retoId!);
      final completo = reto.copyWith(preguntas: preguntas);
      // Bloqueos según el servidor. Si la función no está aplicada, se usa
      // `bloqueado` del detalle (hay estudiante seleccionado).
      EstadoEdicionReto? estado;
      try {
        estado = await _repo.estadoEdicionReto(_retoId!);
      } catch (e, st) {
        debugPrint('[reto-form] estado_edicion_reto FALLÓ: $e\n$st');
      }
      state = state.copyWith(
        isLoading: false,
        modoBloqueado: completo.bloqueado,
        estadoEdicion: estado,
        limpiarEstado: true,
      );
      return completo;
    } catch (e, st) {
      debugPrint('[reto-form] cargar FALLÓ: $e\n$st');
      state = state.copyWith(
        isLoading: false,
        errorMessage: traducirExcepcion(e),
      );
      return null;
    }
  }

  /// Guarda el reto. Si [publicar] es true, lo publica; si no, lo deja en
  /// borrador.
  ///
  /// Devuelve `null` si todo salió bien, o el mensaje de error si falló.
  /// (Antes devolvía el id del reto en caso de éxito y la pantalla lo trataba
  /// como error: por eso "Publicar" y "Guardar borrador" no hacían nada.)
  Future<String?> guardar(
    Map<String, dynamic> datos, {
    required bool publicar,
  }) async {
    state = state.copyWith(isSaving: true, limpiarError: true);
    try {
      datos['publicar'] = publicar;
      await _repo.guardarReto(_retoId, datos);
      state = state.copyWith(isSaving: false);
      return null;
    } catch (e, st) {
      debugPrint('[reto-form] guardar FALLÓ: $e\n$st');
      state = state.copyWith(
        isSaving: false,
        codigoError: codigoErrorExcepcion(e),
      );
      return traducirExcepcion(e);
    }
  }
}

final retoFormControllerProvider = StateNotifierProvider.autoDispose
    .family<RetoFormController, RetoFormState, String?>(
  (ref, retoId) =>
      RetoFormController(ref.watch(retosRepositoryProvider), retoId),
);
