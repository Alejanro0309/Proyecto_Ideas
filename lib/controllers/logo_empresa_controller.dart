import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/logos.dart';
import '../core/utils/validar_imagen.dart';
import 'providers.dart';
import 'reto_logos_controller.dart';

/// Estado del logo de la empresa con sesión.
class LogoEmpresaState {
  const LogoEmpresaState({
    this.empresaId,
    this.version,
    this.cargando = false,
    this.subiendo = false,
    this.error,
  });

  const LogoEmpresaState.sinSesion()
      : empresaId = null,
        version = null,
        cargando = false,
        subiendo = false,
        error = null;

  const LogoEmpresaState.cargando()
      : empresaId = null,
        version = null,
        cargando = true,
        subiendo = false,
        error = null;

  /// Id de la empresa (usuario autenticado).
  final String? empresaId;

  /// Versión del logo que da el servidor; null = no tiene logo.
  final int? version;

  final bool cargando;
  final bool subiendo;
  final String? error;

  bool get tieneLogo => version != null;

  /// URL pública con `?v=` para esquivar la caché.
  String? get url =>
      empresaId == null ? null : LogoUrls.url(empresaId!, version);

  LogoEmpresaState copiar({
    String? empresaId,
    int? version,
    bool? limpiarVersion,
    bool? cargando,
    bool? subiendo,
    String? error,
    bool limpiarError = false,
  }) {
    return LogoEmpresaState(
      empresaId: empresaId ?? this.empresaId,
      version: limpiarVersion == true ? null : (version ?? this.version),
      cargando: cargando ?? this.cargando,
      subiendo: subiendo ?? this.subiendo,
      error: limpiarError ? null : (error ?? this.error),
    );
  }
}

/// Logo de la empresa autenticada: leer la versión, subir, cambiar y quitar.
///
/// Está atado al id del usuario: al cambiar de cuenta se vuelve a cargar y
/// nunca se muestra el logo de otra empresa. Es `autoDispose`, así que al salir
/// de la pantalla se libera.
class LogoEmpresaController extends AutoDisposeNotifier<LogoEmpresaState> {
  bool _primera = true;
  bool _dispuesto = false;
  String? _usuarioPedida;

  @override
  LogoEmpresaState build() {
    _dispuesto = false;
    ref.onDispose(() => _dispuesto = true);
    final id = ref.watch(currentUserProvider)?.id;
    if (_primera || id != _usuarioPedida) {
      _primera = false;
      _usuarioPedida = id;
      state = id == null
          ? const LogoEmpresaState.sinSesion()
          : const LogoEmpresaState.cargando();
      if (id != null) {
        Future.microtask(() => _cargarVersion(id));
      }
    }
    return state;
  }

  Future<void> _cargarVersion(String id) async {
    try {
      final version = await _pedirVersion();
      if (_usuarioPedida != id) return;
      state = LogoEmpresaState(empresaId: id, version: version);
    } catch (e) {
      debugPrint('[logo-empresa] no se pudo leer la versión: $e');
      if (_usuarioPedida != id) return;
      state = LogoEmpresaState(
        empresaId: id,
        error: 'No pudimos cargar tu logo. Intenta de nuevo.',
      );
    }
  }

  /// `mi_logo_version()`: null si la empresa no tiene logo.
  Future<int?> _pedirVersion() async {
    final crudo = await ref.read(supabaseClientProvider).rpc('mi_logo_version');
    return _aEntero(crudo);
  }

  static int? _aEntero(dynamic crudo) {
    if (crudo == null) return null;
    if (crudo is int) return crudo;
    if (crudo is num) return crudo.toInt();
    return int.tryParse(crudo.toString());
  }

  /// Sube (o reemplaza) el logo. Devuelve true si se subió.
  Future<bool> subir(Uint8List bytes, TipoImagen tipo) async {
    final id = _usuarioPedida;
    if (id == null || state.subiendo) return false;

    state = state.copiar(cargando: false, subiendo: true, limpiarError: true);
    try {
      await ref.read(supabaseClientProvider).storage.from(LogoBucket.nombre).uploadBinary(
            LogoBucket.ruta(id),
            bytes,
            fileOptions: FileOptions(
              contentType: tipo.contentType,
              cacheControl: 'public, max-age=3600',
              upsert: true,
            ),
          );

      // Versión nueva para que el `?v=` esquive la caché. Si el servidor no la
      // devuelve, se usa la hora actual como respaldo.
      int? version;
      try {
        version = await _pedirVersion();
      } catch (_) {}
      if (_dispuesto) return true;
      state = LogoEmpresaState(
        empresaId: id,
        version: version ?? DateTime.now().millisecondsSinceEpoch ~/ 1000,
      );
      // El caché público de logos (Explorar retos) se actualiza al instante.
      ref.read(retoLogosProvider.notifier).actualizarEmpresa(id, state.version);
      return true;
    } on StorageException catch (e) {
      debugPrint('[logo-empresa] StorageException: '
          'status=${e.statusCode} error=${e.error} message=${e.message}');
      state = state.copiar(subiendo: false, error: _mensajeStorage(e));
      return false;
    } catch (e) {
      debugPrint('[logo-empresa] error al subir: $e');
      state = state.copiar(subiendo: false, error: _mensajeGenerico(e));
      return false;
    }
  }

  /// Quita el logo y vuelve el placeholder.
  Future<bool> quitar() async {
    final id = _usuarioPedida;
    if (id == null || state.subiendo) return false;
    if (!state.tieneLogo) return true;

    state = state.copiar(subiendo: true, limpiarError: true);
    try {
      await ref
          .read(supabaseClientProvider)
          .storage
          .from(LogoBucket.nombre)
          .remove([LogoBucket.ruta(id)]);
      if (_dispuesto) return true;
      state = LogoEmpresaState(empresaId: id);
      // Quitar el logo también se refleja al instante en Explorar retos.
      ref.read(retoLogosProvider.notifier).actualizarEmpresa(id, null);
      return true;
    } on StorageException catch (e) {
      debugPrint('[logo-empresa] StorageException al quitar: '
          'status=${e.statusCode} error=${e.error} message=${e.message}');
      state = state.copiar(subiendo: false, error: _mensajeStorage(e));
      return false;
    } catch (e) {
      debugPrint('[logo-empresa] error al quitar: $e');
      state = state.copiar(subiendo: false, error: _mensajeGenerico(e));
      return false;
    }
  }

  /// Limpia el mensaje de error (por ejemplo, al cerrar el diálogo).
  void limpiarError() {
    if (state.error != null) state = state.copiar(limpiarError: true);
  }

  String _mensajeStorage(StorageException e) {
    switch (e.statusCode) {
      case '403':
        return 'No tienes permiso para subir logos.';
      case '413':
        return 'La imagen pesa más de 2 MB.';
      case '415':
        return 'Formato no permitido (PNG, JPG o WebP).';
      default:
        return 'No pudimos subir el logo. Intenta de nuevo.';
    }
  }

  String _mensajeGenerico(Object e) {
    // Sin red (SocketException / HandshakeException / ClientException).
    if (e is SocketException ||
        e is HttpException ||
        e.toString().contains('Failed host lookup') ||
        e.toString().contains('Network is unreachable') ||
        e.toString().contains('Connection refused')) {
      return 'No pudimos subir el logo. Revisa tu conexión.';
    }
    return 'No pudimos subir el logo. Intenta de nuevo.';
  }
}

/// Instancia única del controlador (se recicla con el id del usuario).
final logoEmpresaProvider =
    AutoDisposeNotifierProvider<LogoEmpresaController, LogoEmpresaState>(
  LogoEmpresaController.new,
);
