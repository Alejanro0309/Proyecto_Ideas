import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/logos.dart';
import '../core/perf/perf_log.dart';
import 'providers.dart';

/// TTL de los "sin logo": se vuelve a preguntar a los 2 minutos.
const Duration kTtlSinLogo = Duration(minutes: 2);

/// TTL de los logos conocidos: se revalidan cada 5 minutos.
const Duration kTtlConLogo = Duration(minutes: 5);

/// Debounce de `asegurar()`: una sola llamada por ráfaga de resultados.
const Duration kDebounceLogos = Duration(milliseconds: 300);

/// Datos del logo de UNA empresa.
@immutable
class LogoEmpresa {
  const LogoEmpresa({required this.version, required this.consultadoEn});

  /// null = la empresa no tiene logo.
  final int? version;
  final DateTime consultadoEn;

  bool get sinLogo => version == null;
}

/// Caché pública de logos de empresa. NO depende de la sesión: vive mientras
/// dura la app y sobrevive a la navegación, al refresco de pantalla y a los
/// eventos de autenticación con el mismo usuario.
class RetoLogos {
  const RetoLogos({
    this.retoAEmpresa = const {},
    this.logos = const {},
    this.consultadosEn = const {},
  });

  /// retoId -> empresaId. Diez retos de la misma empresa comparten una entrada.
  final Map<String, String> retoAEmpresa;

  /// empresaId -> logo (versión o "sin logo") y cuándo se consultó.
  final Map<String, LogoEmpresa> logos;

  /// retoId -> cuándo se preguntó por última vez.
  final Map<String, DateTime> consultadosEn;

  LogoEmpresa? datosDe(String retoId) {
    final empresa = retoAEmpresa[retoId];
    if (empresa == null) return null;
    return logos[empresa];
  }

  bool tieneLogo(String retoId) {
    final datos = datosDe(retoId);
    return datos != null && !datos.sinLogo;
  }

  /// URL pública del logo de un reto; null si no hay entrada o no tiene logo.
  String? urlDe(String retoId) {
    final empresa = retoAEmpresa[retoId];
    if (empresa == null) return null;
    final datos = logos[empresa];
    if (datos == null || datos.sinLogo) return null;
    return LogoUrls.url(empresa, datos.version);
  }

  /// ¿Hay que volver a preguntar por este reto?
  bool necesitaRevalidar(String retoId, DateTime ahora) {
    final cuando = consultadosEn[retoId];
    if (cuando == null) return true;
    final ttl = tieneLogo(retoId) ? kTtlConLogo : kTtlSinLogo;
    return ahora.difference(cuando) > ttl;
  }

  /// Mezcla una respuesta exitosa con lo que ya se sabía (nunca sobrescribe
  /// con menos: solo cambia una entrada cuando el servidor responde bien).
  RetoLogos fusionar({
    required List<String> idsConsultados,
    required Map<String, String> retoEmpresa,
    required Map<String, int> versiones,
  }) {
    final nuevoRetoAEmpresa = {...retoAEmpresa};
    final nuevosLogos = {...logos};
    final nuevosConsultados = {...consultadosEn};
    final ahora = DateTime.now();

    for (final id in idsConsultados) {
      nuevosConsultados[id] = ahora;
      final empresa = retoEmpresa[id];
      if (empresa == null) continue;
      nuevoRetoAEmpresa[id] = empresa;
      final version = versiones[empresa];
      if (version == null) continue;
      final previo = nuevosLogos[empresa];
      if (previo == null || previo.version != version) {
        nuevosLogos[empresa] =
            LogoEmpresa(version: version, consultadoEn: ahora);
      }
    }

    return RetoLogos(
      retoAEmpresa: nuevoRetoAEmpresa,
      logos: nuevosLogos,
      consultadosEn: nuevosConsultados,
    );
  }

  /// Marca una empresa con una versión concreta (subida o quita del perfil).
  RetoLogos conEmpresaActualizada(String empresaId, int? version) => RetoLogos(
        retoAEmpresa: retoAEmpresa,
        logos: {
          ...logos,
          empresaId: LogoEmpresa(version: version, consultadoEn: DateTime.now()),
        },
        consultadosEn: consultadosEn,
      );

  /// Ids de los que se sabe algo (para revalidar en segundo plano).
  List<String> get idsConocidos => consultadosEn.keys.toList();
}

/// Guarda los logos de las páginas de retos. No es `autoDispose`: el caché es
/// información pública y debe sobrevivir a la navegación.
class RetoLogosController extends Notifier<RetoLogos> {
  static const int _tamanoLote = 100;

  Timer? _debounce;
  Timer? _periodico;
  final List<String> _enCola = [];
  bool _periodicoActivo = false;
  bool _disposeRegistrado = false;

  /// El temporizador de revalidación se activa UNA sola vez (la primera vez
  /// que se piden logos), no en cada `build()`: antes se cancelaba y se creaba
  /// un `Timer.periodic` nuevo en CADA reconstrucción del provider.
  void _activarPeriodico() {
    if (_periodicoActivo) return;
    _periodicoActivo = true;
    _periodico = Timer.periodic(kTtlSinLogo, (_) => revalidar());
  }

  /// Se llama al cargar CADA página y al revalidar. Debounce de 300 ms para
  /// que una ráfaga de resultados sea una sola llamada a `logos_de_retos`.
  void asegurar(List<String> retoIds) {
    if (desactivarLogos) {
      PerfLog.note('logos DESACTIVADOS por bandera: asegurar ignorado');
      return;
    }
    PerfLog.tick('logo.asegurar');
    _activarPeriodico();
    _enCola.addAll(retoIds.where((id) => id.isNotEmpty));
    _debounce?.cancel();
    _debounce = Timer(kDebounceLogos, _vaciarCola);
  }

  /// Revalida en segundo plano lo que ya se conoce (al volver a la pestaña o
  /// a la app, al hacer pull-to-refresh…). Se sigue mostrando lo que había
  /// hasta que llega lo nuevo.
  void revalidar() {
    final ahora = DateTime.now();
    final pendientes = state.idsConocidos
        .where((id) => state.necesitaRevalidar(id, ahora))
        .toList();
    if (pendientes.isEmpty) return;
    asegurar(pendientes);
  }

  /// Actualiza una empresa sin esperar al TTL: se usa al subir o quitar el logo
  /// desde el perfil, para que el cambio se vea de inmediato en el mismo
  /// dispositivo.
  void actualizarEmpresa(String empresaId, int? version) {
    state = state.conEmpresaActualizada(empresaId, version);
  }

  @override
  RetoLogos build() {
    _debounce?.cancel();
    _debounce = null;
    if (!_disposeRegistrado) {
      _disposeRegistrado = true;
      ref.onDispose(() {
        _debounce?.cancel();
        _periodico?.cancel();
        _enCola.clear();
      });
    }
    return const RetoLogos();
  }

  void _vaciarCola() {
    if (_enCola.isEmpty) return;
    final ids = _enCola.toSet().toList();
    _enCola.clear();
    _pedir(ids);
  }

  Future<void> _pedir(List<String> ids) async {
    final ahora = DateTime.now();
    final pendientes =
        ids.where((id) => state.necesitaRevalidar(id, ahora)).toList();
    if (pendientes.isEmpty) return;

    for (var i = 0; i < pendientes.length; i += _tamanoLote) {
      final fin = (i + _tamanoLote).clamp(0, pendientes.length);
      final lote = pendientes.sublist(i, fin);
      try {
        final respuesta = await ref
            .read(supabaseClientProvider)
            .rpc('logos_de_retos', params: {'p_reto_ids': lote});

        final retoEmpresa = <String, String>{};
        final versiones = <String, int>{};
        for (final fila in (respuesta as List)) {
          final mapa = Map<String, dynamic>.from(fila as Map);
          final retoId = mapa['reto_id'];
          final empresaId = mapa['empresa_id'];
          if (retoId is! String || empresaId is! String) continue;
          retoEmpresa[retoId] = empresaId;
          final version = (mapa['version'] as num?)?.toInt();
          if (version != null) versiones[empresaId] = version;
        }
        PerfLog.tick('logo.cache');
        state = state.fusionar(
          idsConsultados: lote,
          retoEmpresa: retoEmpresa,
          versiones: versiones,
        );
      } catch (e) {
        // Un error de red, un timeout o una cancelación NO tocan el caché: se
        // conserva lo que ya se mostraba y se reintentará cuando toque.
        debugPrint('[reto-logos] no se pudo revalidar (no se tocó el caché): $e');
      }
    }
  }
}

/// Caché de logos de empresa: vive mientras dura la app.
final retoLogosProvider = NotifierProvider<RetoLogosController, RetoLogos>(
  RetoLogosController.new,
);
