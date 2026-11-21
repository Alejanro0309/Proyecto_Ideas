import 'package:flutter/foundation.dart';

/// Instrumentación TEMPORAL de rendimiento (FASE 1).
///
/// Se activa con `--dart-define=PERF_LOG=true` (funciona en release) o en
/// debug. No imprime contraseñas ni tokens: solo nombres de evento y
/// contadores. Para quitarla, borra este archivo y las llamadas `PerfLog.*`.
///
/// Uso:
///   flutter build web --release --dart-define=PERF_LOG=true
///   flutter run -d chrome --release --dart-define=PERF_LOG=true
bool get perfLogEnabled => kDebugMode || _perfLogPedida;

const bool _perfLogPedida = bool.fromEnvironment('PERF_LOG');

/// Banderas de aislamiento (apagar piezas para encontrar el congelamiento).
const bool _desactivarRealtime = bool.fromEnvironment('DISABLE_REALTIME');
const bool _desactivarLogos = bool.fromEnvironment('DISABLE_LOGOS');
const bool _desactivarNotificaciones =
    bool.fromEnvironment('DISABLE_NOTIFICACIONES');

bool get desactivarRealtime => _desactivarRealtime;
bool get desactivarLogos => _desactivarLogos;
bool get desactivarNotificaciones => _desactivarNotificaciones;

/// Contador por segundo con perro guardián.
///
/// Si una clave pasa de [limite] veces en el mismo segundo, imprime el nombre
/// y el stack: así se ve qué está en bucle sin tener que leer miles de líneas.
abstract final class PerfLog {
  static const int limitePorSegundo = 30;

  static final Map<String, int> _conteos = <String, int>{};
  static int _segundoActual = -1;
  static final Set<String> _yaAvisados = <String>{};

  /// Registra UNA ocurrencia de [clave].
  static void tick(String clave) {
    if (!perfLogEnabled) return;
    final segundo = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    if (segundo != _segundoActual) {
      _segundoActual = segundo;
      _conteos.clear();
      _yaAvisados.clear();
    }
    final n = (_conteos[clave] ?? 0) + 1;
    _conteos[clave] = n;
    if (n > limitePorSegundo && _yaAvisados.add(clave)) {
      debugPrint('[PERF] "$clave" va $n veces en el mismo segundo '
          '(límite $limitePorSegundo). Stack:');
      debugPrint(StackTrace.current.toString());
    }
  }

  /// Evento puntual (una navegación, una suscripción, un error).
  static void note(String mensaje) {
    if (!perfLogEnabled) return;
    debugPrint('[PERF] $mensaje');
  }

  /// Resumen del último segundo completo (para ver el total por tipo).
  static void resumen() {
    if (!perfLogEnabled) return;
    if (_conteos.isEmpty) return;
    final entradas = [..._conteos.entries]..sort((a, b) => b.value.compareTo(a.value));
    debugPrint('[PERF] resumen/s: '
        '${entradas.take(12).map((e) => '${e.key}=${e.value}').join(' ')}');
  }
}
